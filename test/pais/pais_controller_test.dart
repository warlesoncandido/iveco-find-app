import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:iveco_find/src/core/pais/pais_controller.dart';
import 'package:iveco_find/src/modules/home/controllers/home_controller.dart';
import 'package:iveco_find/src/shared/utils/failure.dart';

import '../user/fakes.dart';
import 'fakes.dart';

/// Implementação do storage que sempre falha.
class _BrokenStorage extends FakeLocalStorage {
  @override
  Future<String?> getString(String key) => throw Exception('disco');

  @override
  Future<void> setString(String key, String value) => throw Exception('disco');
}

void main() {
  late FakeLocalStorage storage;
  late FakePaisRepository repository;
  late int resets;

  PaisController build({FakeLocalStorage? custom}) => PaisController(
    storage: custom ?? storage,
    repository: repository,
    onSwitch: () async => resets++,
  );

  setUp(() {
    storage = FakeLocalStorage();
    repository = FakePaisRepository();
    resets = 0;
  });

  test(
    'primeiro login: sem país salvo, nada pré-marcado e sem X-Pais',
    () async {
      final controller = build();
      await controller.load();
      expect(await controller.loadPaises(), isTrue);
      expect(controller.paises, [brasil, argentina]);
      expect(controller.saved, isNull);
      expect(controller.codigo, isNull);

      await controller.select(argentina);
      expect(controller.codigo, 'AR');
      expect(storage.values['pais'], 'AR');
    },
  );

  test('login seguinte: país salvo BR fica pré-marcado', () async {
    storage.values['pais'] = 'BR';
    final controller = build();
    await controller.load();
    await controller.loadPaises();
    expect(controller.saved, brasil);
    // Pré-marcar não escolhe: o país da sessão só vem da escolha.
    expect(controller.codigo, isNull);
  });

  test('país salvo que não vem em /paises não fica pré-marcado', () async {
    storage.values['pais'] = 'AR';
    repository.paises = [brasil];
    final controller = build();
    await controller.load();
    await controller.loadPaises();
    expect(controller.saved, isNull);
    expect(await controller.restore(), isFalse);
    expect(controller.codigo, isNull);
  });

  test('reabertura com sessão e país salvo válido: entra direto', () async {
    storage.values['pais'] = 'AR';
    final controller = build();
    await controller.load();
    expect(await controller.restore(), isTrue);
    expect(controller.current, argentina);
  });

  test(
    'reabertura sem país salvo: precisa escolher (sem chamar /paises)',
    () async {
      final controller = build();
      await controller.load();
      expect(await controller.restore(), isFalse);
      expect(repository.calls, 0);
    },
  );

  test('/paises falha: guarda a falha e não entra', () async {
    storage.values['pais'] = 'BR';
    repository.failure = Failure(message: 'sem rede');
    final controller = build();
    await controller.load();
    expect(await controller.restore(), isFalse);
    expect(controller.failure?.message, 'sem rede');
    expect(controller.codigo, isNull);

    // Tentar de novo depois que a rede volta.
    repository.failure = null;
    expect(await controller.loadPaises(), isTrue);
    expect(controller.failure, isNull);
    expect(controller.saved, brasil);
  });

  test(
    'storage com falha: load vira "sem país" e select aplica mesmo assim',
    () async {
      final controller = build(custom: _BrokenStorage());
      await controller.load();
      await controller.loadPaises();
      expect(controller.saved, isNull);
      await controller.select(brasil);
      expect(controller.codigo, 'BR');
    },
  );

  test(
    'troca: descarta os dados do país anterior antes de aplicar o novo',
    () async {
      final codigosNoReset = <String?>[];
      late final PaisController controller;
      controller = PaisController(
        storage: storage,
        repository: repository,
        onSwitch: () async => codigosNoReset.add(controller.codigo),
      );
      await controller.loadPaises();
      await controller.select(brasil);
      final generation = controller.generation;

      await controller.switchTo(argentina);
      // O reset roda com o país anterior ainda aplicado, uma vez.
      expect(codigosNoReset, ['BR']);
      expect(controller.codigo, 'AR');
      expect(controller.generation, generation + 1);
      expect(storage.values['pais'], 'AR');

      // Mesmo país: nada muda.
      await controller.switchTo(argentina);
      expect(codigosNoReset, ['BR']);
      expect(controller.generation, generation + 1);
    },
  );

  test('logout: sai do país, mantém a escolha gravada e o idioma', () async {
    storage.values['locale'] = 'es';
    storage.values['auth'] = json.encode({'token': 't'});
    final controller = build();
    await controller.loadPaises();
    await controller.select(argentina);

    final home = HomeController(
      authRepository: FakeAuthRepository(),
      storage: storage,
      paisController: controller,
    );
    await home.logout(onSuccess: () {});

    expect(controller.codigo, isNull);
    expect(storage.values['pais'], 'AR');
    expect(storage.values['locale'], 'es');
    expect(storage.values.containsKey('auth'), isFalse);

    // Próxima entrada: AR pré-marcado.
    final next = build();
    await next.load();
    await next.loadPaises();
    expect(next.saved, argentina);
  });

  test('logout/login em outro país descarta os dados do anterior', () async {
    final controller = build();
    await controller.loadPaises();

    // Primeira escolha da execução: nada a descartar.
    await controller.select(brasil);
    expect(resets, 0);
    final generation = controller.generation;

    // Logout e nova entrada no mesmo país: nada a descartar.
    controller.clearSession();
    await controller.select(brasil);
    expect(resets, 0);
    expect(controller.generation, generation);

    // Logout (ou sessão expirada) e entrada na Argentina: descarta o Brasil.
    controller.clearSession();
    await controller.select(argentina);
    expect(resets, 1);
    expect(controller.generation, generation + 1);
    expect(controller.codigo, 'AR');
  });

  test('reabertura: restaurar o país salvo não descarta nada', () async {
    storage.values['pais'] = 'AR';
    final controller = build();
    await controller.load();
    expect(await controller.restore(), isTrue);
    expect(resets, 0);
  });

  test('/paises sem o país da sessão: codigo volta a null', () async {
    final controller = build();
    await controller.loadPaises();
    await controller.select(argentina);
    expect(controller.codigo, 'AR');

    repository.paises = [brasil];
    expect(await controller.loadPaises(), isTrue);
    expect(controller.codigo, isNull);
    expect(controller.current, isNull);
  });
}
