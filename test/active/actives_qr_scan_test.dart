import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:iveco_find/src/core/l10n/locale_controller.dart';
import 'package:iveco_find/src/core/l10n/localized_app.dart';
import 'package:iveco_find/src/modules/home/controllers/home_controller.dart';
import 'package:iveco_find/src/modules/home/pages/actives/actives_module.dart';
import 'package:iveco_find/src/modules/home/pages/actives/controllers/actives_controller.dart';
import 'package:iveco_find/src/modules/home/pages/actives/pages/actives_page.dart';
import 'package:iveco_find/src/modules/home/pages/actives/pages/qr_scanner_page.dart';
import 'package:iveco_find/src/shared/models/active_summary_model.dart';
import 'package:iveco_find/src/shared/models/pagination_model.dart';
import 'package:iveco_find/src/shared/repositories/active_repository.dart';
import 'package:iveco_find/src/shared/utils/failure.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../helpers/localized_app.dart';
import '../user/fakes.dart';

class _FakeGoRouterState extends Fake implements GoRouterState {}

class FakeActiveRepository implements ActiveRepository {
  final queries = <String>[];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Future<Either<Failure, PaginationModel>> getActives({
    required int page,
    String query = '',
    String? status,
    int pageSize = 25,
  }) async {
    queries.add(query);
    return Right(
      PaginationModel(
        total: 0,
        page: page,
        maxPerPage: 25,
        items: const <ActiveSummaryModel>[],
      ),
    );
  }
}

void main() {
  const id = '3f2b9c1e-0000-4000-8000-000000000001';

  late FakeActiveRepository repo;
  late GoRouter router;

  /// Valor que o leitor falso devolve no `pop` (null = cancelar).
  String? lido;

  setUp(() {
    repo = FakeActiveRepository();
    GetIt.instance.registerSingleton(ActivesController(repository: repo));
    GetIt.instance.registerSingleton(
      HomeController(
        authRepository: FakeAuthRepository(),
        storage: FakeLocalStorage(),
      ),
    );
    router = GoRouter(
      initialLocation: '/actives',
      routes: [
        GoRoute(
          path: '/actives',
          builder: (context, state) => const ActivesPage(),
          routes: [
            GoRoute(
              name: 'qr-scanner',
              path: 'qr-scanner',
              builder: (context, state) => Scaffold(
                body: TextButton(
                  onPressed: () => context.pop(lido),
                  child: const Text('ler'),
                ),
              ),
            ),
            GoRoute(
              name: 'active-details',
              path: 'active-details',
              builder: (context, state) =>
                  Scaffold(body: Text('detalhes ${state.extra}')),
            ),
          ],
        ),
      ],
    );
  });

  tearDown(() async {
    router.dispose();
    await GetIt.instance.reset();
  });

  Widget app() => MaterialApp.router(
    locale: const Locale('pt'),
    supportedLocales: LocaleController.supportedLocales,
    localizationsDelegates: LocalizedApp.localizationsDelegates,
    routerConfig: router,
  );

  Future<void> scan(WidgetTester tester, String? value) async {
    lido = value;
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('actives-qr-scanner')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ler'));
    await tester.pumpAndSettle();
  }

  testWidgets('etiqueta do Ativo abre os detalhes', (tester) async {
    await scan(tester, 'https://find.exemplo.com/a/$id');
    expect(find.text('detalhes $id'), findsOneWidget);
  });

  testWidgets('etiqueta com barra final e query abre os detalhes', (
    tester,
  ) async {
    await scan(tester, 'http://outro.host/a/$id/?x=1');
    expect(find.text('detalhes $id'), findsOneWidget);
  });

  testWidgets('QR não reconhecido vai para a pesquisa e busca na hora', (
    tester,
  ) async {
    await scan(tester, 'PAT-00123');
    expect(find.textContaining('detalhes'), findsNothing);
    expect(find.text('PAT-00123'), findsOneWidget);
    expect(repo.queries.last, 'PAT-00123');
    expect(GetIt.instance.get<ActivesController>().currentPage, 1);
  });

  testWidgets('cancelar não muda a lista', (tester) async {
    await scan(tester, null);
    expect(find.byType(ActivesPage), findsOneWidget);
    expect(repo.queries, ['']);
  });

  testWidgets('câmera negada mostra a mensagem', (tester) async {
    await tester.pumpWidget(
      localizedApp(
        home: const QrScannerError(
          error: MobileScannerException(
            errorCode: MobileScannerErrorCode.permissionDenied,
          ),
        ),
      ),
    );
    expect(find.text('Sem acesso à câmera'), findsOneWidget);
  });

  testWidgets('câmera indisponível mostra a mensagem', (tester) async {
    await tester.pumpWidget(
      localizedApp(
        home: const QrScannerError(
          error: MobileScannerException(
            errorCode: MobileScannerErrorCode.unsupported,
          ),
        ),
      ),
    );
    expect(find.text('Câmera indisponível neste dispositivo.'), findsOneWidget);
  });

  testWidgets('activiesModule registra a rota qr-scanner com o leitor', (
    tester,
  ) async {
    final route = activiesModule.routes.whereType<GoRoute>().firstWhere(
      (r) => r.name == 'qr-scanner',
    );
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));
    expect(route.builder!(context, _FakeGoRouterState()), isA<QrScannerPage>());
  });

  testWidgets(
    'em Windows o botão do leitor não aparece',
    (tester) async {
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('actives-qr-scanner')), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'em Linux o botão do leitor não aparece',
    (tester) async {
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('actives-qr-scanner')), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.linux),
  );

  testWidgets('o campo de pesquisa começa com a busca salva no controller', (
    tester,
  ) async {
    GetIt.instance.get<ActivesController>().query = 'PAT-00999';
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('PAT-00999'), findsOneWidget);
    expect(repo.queries, ['PAT-00999']);
  });
}
