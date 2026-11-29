import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:iveco_find/src/modules/home/pages/actives/controllers/move_active_controller.dart';
import 'package:iveco_find/src/modules/home/pages/actives/pages/move_active_page.dart';
import 'package:iveco_find/src/shared/enums/active_status.dart';
import 'package:iveco_find/src/shared/enums/movement_type.dart';
import 'package:iveco_find/src/shared/models/active_model.dart';
import 'package:iveco_find/src/shared/models/valid_movement_model.dart';
import 'package:iveco_find/src/shared/repositories/active_repository.dart';
import 'package:iveco_find/src/shared/repositories/location_repository.dart';
import 'package:iveco_find/src/shared/repositories/section_repository.dart';

import '../helpers/localized_app.dart';
import '../user/fakes.dart';

Map<String, dynamic> _ref(String id, String nome) => {
  'id': id,
  'nome': nome,
  'ativo': true,
};

Map<String, dynamic> _item(String id, {Map<String, dynamic>? kitPosse}) => {
  'id': id,
  'codigoInterno': 'FER-$id',
  'nome': 'Chave $id',
  'status': 'DISPONIVEL',
  'tipoAtivo': _ref('t1', 'Ferramenta'),
  'categoria': null,
  'setor': _ref('s1', 'Almoxarifado'),
  'localidade': _ref('l1', 'Sete Lagoas'),
  'responsavel': null,
  'ultimaMovimentacaoEm': '2026-01-10T12:00:00Z',
  'versao': 2,
  'kitPosse': kitPosse,
};

/// Kit 2 Disponível; `emUso` = a Chave está com a posse do Kit 1.
ActiveModel _kit2({required bool emUso}) => ActiveModel.fromJson({
  'id': 'k2',
  'codigoInterno': 'KIT-000002',
  'nome': 'Kit 2',
  'tipoAtivo': _ref('tk', 'Kit'),
  'setor': _ref('s1', 'Almoxarifado'),
  'localidade': _ref('l1', 'Sete Lagoas'),
  'status': 'DISPONIVEL',
  'dataEntrada': '2026-01-10',
  'ultimaMovimentacaoEm': '2026-01-10T12:00:00Z',
  'ultimaMovimentacaoPor': _ref('u1', 'Maria'),
  'versao': 1,
  'criadoEm': '2026-01-10T12:00:00Z',
  'atualizadoEm': '2026-01-10T12:00:00Z',
  'ehKit': true,
  'kits': <Map<String, dynamic>>[],
  'kitPosse': null,
  'itens': [
    _item('1'),
    _item(
      'chave',
      kitPosse: emUso
          ? {'id': 'k1', 'codigoInterno': 'KIT-000001', 'nome': 'Kit 1'}
          : null,
    ),
  ],
});

final _saida = ValidMovementModel(
  tipo: MovementType.saidaParaUso,
  statusDestino: ActiveStatus.emUso,
  setor: SectionRule.opcional,
  exigeObservacao: false,
);

void main() {
  late FakeClientDio dio;

  setUp(() {
    dio = FakeClientDio()
      // Toda chamada falha: localidades vêm vazias e a movimentação mostra o
      // erro em vez de sair da tela (não há rota para o `pop`).
      ..error = problemDetails(500, 'ERRO', 'falhou');
    GetIt.instance.registerSingleton<MoveActiveController>(
      MoveActiveController(
        repository: ActiveRepository(dio: dio),
        locationRepository: LocationRepository(dio: dio),
        sectionRepository: SectionRepository(dio: dio),
      ),
    );
  });

  tearDown(() => GetIt.instance.reset());

  Future<void> pump(WidgetTester tester, ActiveModel kit) async {
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      localizedApp(
        home: MoveActivePage(active: kit, movements: [_saida]),
      ),
    );
    await tester.pumpAndSettle();
  }

  List<DioCall> movimentacoes() =>
      dio.calls.where((c) => c.path.endsWith('/movimentacoes')).toList();

  testWidgets('aviso do Kit lista a ferramenta em uso pelo outro Kit', (
    tester,
  ) async {
    await pump(tester, _kit2(emUso: true));
    expect(find.text('1 item acompanhará a movimentação.'), findsOneWidget);
    expect(find.text('Em uso por outro Kit:'), findsOneWidget);
    expect(find.text('Em uso pelo Kit KIT-000001'), findsOneWidget);
  });

  testWidgets('Cancelar no diálogo: nada é enviado', (tester) async {
    await pump(tester, _kit2(emUso: true));
    await tester.tap(find.text('Registrar movimentação'));
    await tester.pumpAndSettle();

    expect(find.text('Ferramenta já em uso'), findsOneWidget);
    expect(
      find.text('FER-chave · Chave chave — em uso pelo Kit KIT-000001'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(find.text('Ferramenta já em uso'), findsNothing);
    expect(movimentacoes(), isEmpty);
  });

  testWidgets('OK no diálogo: a movimentação do Kit é enviada', (tester) async {
    await pump(tester, _kit2(emUso: true));
    await tester.tap(find.text('Registrar movimentação'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    final call = movimentacoes().single;
    expect(call.path, '/api/v1/ativos/k2/movimentacoes');
    expect((call.data as Map)['tipo'], 'SAIDA_PARA_USO');
  });

  testWidgets('sem ferramenta em uso: envia direto, sem diálogo', (
    tester,
  ) async {
    await pump(tester, _kit2(emUso: false));
    await tester.tap(find.text('Registrar movimentação'));
    await tester.pumpAndSettle();

    expect(find.text('Ferramenta já em uso'), findsNothing);
    expect(movimentacoes(), hasLength(1));
  });
}
