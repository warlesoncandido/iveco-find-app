import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:iveco_find/src/core/injections/injections.dart';
import 'package:iveco_find/src/core/l10n/locale_controller.dart';
import 'package:iveco_find/src/core/l10n/localized_app.dart';
import 'package:iveco_find/src/core/pais/pais_controller.dart';
import 'package:iveco_find/src/core/services/dio_client.dart';
import 'package:iveco_find/src/core/services/i_local_storage.dart';
import 'package:iveco_find/src/modules/home/controllers/home_controller.dart';
import 'package:iveco_find/src/modules/home/pages/actives/controllers/active_attachments_controller.dart';
import 'package:iveco_find/src/modules/home/pages/actives/controllers/actives_controller.dart';
import 'package:iveco_find/src/modules/home/pages/actives/controllers/add_or_edit_active_controller.dart';
import 'package:iveco_find/src/modules/home/home_module.dart';
import 'package:iveco_find/src/modules/home/pages/settings/pages/settings_page.dart';
import 'package:iveco_find/src/shared/services/attachment_cache/attachment_cache.dart';
import 'package:iveco_find/src/shared/repositories/auth_repository.dart';

import '../helpers/localized_app.dart';
import '../user/fakes.dart';
import 'fakes.dart';

void main() {
  late FakeLocalStorage storage;
  late FakePaisRepository repository;

  setUp(() {
    storage = FakeLocalStorage();
    repository = FakePaisRepository();
    L10n.locale = LocaleController.portugueseBrazil;
  });

  tearDown(() => GetIt.instance.reset());

  testWidgets(
    'troca em Configurações: sem login, grava, descarta os dados e volta à Home',
    (tester) async {
      var resets = 0;
      var switched = 0;
      final controller = PaisController(
        storage: storage,
        repository: repository,
        onSwitch: () async => resets++,
      );
      await controller.loadPaises();
      await controller.select(brasil);
      final localeController = LocaleController(
        storage: storage,
        systemLocale: () => const Locale('pt', 'BR'),
      );

      await tester.pumpWidget(
        localizedApp(
          home: SettingsPage(
            controller: localeController,
            paisController: controller,
            onPaisSwitched: () => switched++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('País'), findsOneWidget);
      expect(
        tester
            .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
            .groupValue,
        'BR',
      );

      // Mesmo país: nada acontece.
      await tester.tap(find.text('Brasil'));
      await tester.pumpAndSettle();
      expect(resets, 0);
      expect(switched, 0);

      await tester.tap(find.text('Argentina'));
      await tester.pumpAndSettle();

      expect(resets, 1);
      expect(switched, 1);
      expect(controller.codigo, 'AR');
      expect(storage.values['pais'], 'AR');
      // /paises já carregado: a troca não chama a API (nem login).
      expect(repository.calls, 1);
    },
  );

  test(
    'resetCountryData recria os singletons de dados e mantém os do app',
    () async {
      final caches = <MemoryAttachmentCache>[];
      Injections.inittialized(
        storage: storage,
        attachmentCache: () {
          final cache = MemoryAttachmentCache();
          caches.add(cache);
          return cache;
        },
      );
      final getIt = GetIt.instance;
      final pais = getIt.get<PaisController>();
      final keep = [
        getIt.get<LocalStorage>(),
        getIt.get<LocaleController>(),
        getIt.get<ClientDio>(),
        pais,
      ];
      final actives = getIt.get<ActivesController>();
      final form = getIt.get<AddOrEditActiveController>();
      final home = getIt.get<HomeController>();
      final auth = getIt.get<AuthRepository>();
      final cache = getIt.get<ActiveAttachmentsController>().cache;
      await cache.put('anexo-br', Uint8List.fromList([1, 2, 3]));

      // Troca pelo PaisController (o mesmo caminho da tela).
      await pais.onSwitch!();

      expect([
        getIt.get<LocalStorage>(),
        getIt.get<LocaleController>(),
        getIt.get<ClientDio>(),
        getIt.get<PaisController>(),
      ], keep);
      expect(identical(getIt.get<ActivesController>(), actives), isFalse);
      expect(identical(getIt.get<AddOrEditActiveController>(), form), isFalse);
      expect(identical(getIt.get<HomeController>(), home), isFalse);
      expect(identical(getIt.get<AuthRepository>(), auth), isFalse);
      expect(
        identical(getIt.get<ActiveAttachmentsController>().cache, cache),
        isFalse,
      );
      // O cache do país anterior foi apagado.
      expect(caches, hasLength(2));
      expect(await cache.get('anexo-br', 3), isNull);
      // O HomeController novo segue ligado ao mesmo PaisController (logout).
      expect(getIt.get<HomeController>().paisController, same(pais));

      // Uma segunda troca também funciona.
      await pais.onSwitch!();
      expect(identical(getIt.get<ActivesController>(), actives), isFalse);
    },
  );

  testWidgets('sem onPaisSwitched, a troca volta para a Home do novo país', (
    tester,
  ) async {
    final controller = PaisController(storage: storage, repository: repository);
    await controller.loadPaises();
    await controller.select(brasil);
    final localeController = LocaleController(
      storage: storage,
      systemLocale: () => const Locale('pt', 'BR'),
    );
    await tester.pumpWidget(
      LocalizedApp(
        controller: localeController,
        routerConfig: GoRouter(
          routes: [
            GoRoute(
              path: '/',
              builder: (_, _) => SettingsPage(
                controller: localeController,
                paisController: controller,
              ),
            ),
            GoRoute(
              path: '/home',
              name: '/home',
              builder: (_, _) => const Scaffold(body: Text('TELA HOME')),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Argentina'));
    await tester.pumpAndSettle();
    expect(find.text('TELA HOME'), findsOneWidget);
    expect(controller.codigo, 'AR');
  });

  testWidgets('/home sem país da sessão volta para o login', (tester) async {
    GetIt.instance.registerSingleton<PaisController>(
      PaisController(storage: storage, repository: repository),
    );
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: GoRouter(
          initialLocation: '/home',
          routes: [
            GoRoute(
              path: '/',
              builder: (_, _) => const Scaffold(body: Text('TELA LOGIN')),
            ),
            homeModule,
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('TELA LOGIN'), findsOneWidget);
  });
}
