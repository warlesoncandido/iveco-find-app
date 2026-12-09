import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:iveco_find/src/core/l10n/locale_controller.dart';
import 'package:iveco_find/src/core/l10n/localized_app.dart';
import 'package:iveco_find/src/core/pais/pais_controller.dart';
import 'package:iveco_find/src/modules/auth/controllers/auth_controller.dart';
import 'package:iveco_find/src/modules/auth/controllers/change_password_controller.dart';
import 'package:iveco_find/src/modules/auth/pages/auth_page.dart';
import 'package:iveco_find/src/modules/auth/pages/change_password_page.dart';
import 'package:iveco_find/src/shared/repositories/auth_repository.dart';

import '../user/fakes.dart';
import 'fakes.dart';

Map<String, dynamic> _session({bool mustChange = false}) => {
  'token': 'tok',
  'refreshToken': 'ref',
  'trocaSenhaObrigatoria': mustChange,
  'usuario': {
    'id': 'u1',
    'nome': 'Maria',
    'email': 'maria@iveco.com',
    'perfil': 'GESTOR',
  },
};

/// Rotas do app que importam para o fluxo: login, troca de senha, escolha do
/// país (marcador) e Home (marcador).
GoRouter _router() => GoRouter(
  routes: [
    GoRoute(path: '/', name: '/', builder: (_, _) => const AuthPage()),
    GoRoute(
      path: '/change-password',
      name: 'change-password',
      builder: (_, _) => const ChangePasswordPage(),
    ),
    GoRoute(
      path: '/pais',
      name: 'pais',
      builder: (_, _) => const Scaffold(body: Text('TELA PAIS')),
    ),
    GoRoute(
      path: '/home',
      name: '/home',
      builder: (_, _) => const Scaffold(body: Text('TELA HOME')),
    ),
  ],
);

void main() {
  late FakeLocalStorage storage;
  late FakeClientDio dio;
  late PaisController pais;

  setUp(() {
    storage = FakeLocalStorage();
    dio = FakeClientDio()..response = _session();
    final repository = AuthRepository(dio: dio);
    pais = PaisController(storage: storage, repository: FakePaisRepository());
    L10n.locale = LocaleController.portugueseBrazil;
    GetIt.instance
      ..registerSingleton<PaisController>(pais)
      ..registerSingleton<AuthController>(
        AuthController(storage: storage, repository: repository),
      )
      ..registerSingleton<ChangePasswordController>(
        ChangePasswordController(storage: storage, repository: repository),
      );
  });

  tearDown(() => GetIt.instance.reset());

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pais.load();
    await tester.pumpWidget(
      LocalizedApp(
        controller: LocaleController(
          storage: storage,
          systemLocale: () => const Locale('pt', 'BR'),
        ),
        routerConfig: _router(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('sessão salva e país salvo válido: direto para a Home', (
    tester,
  ) async {
    storage.values['auth'] = json.encode(_session());
    storage.values['pais'] = 'AR';
    await pump(tester);
    expect(find.text('TELA HOME'), findsOneWidget);
    expect(pais.codigo, 'AR');
  });

  testWidgets('sessão salva sem país salvo: escolha do país', (tester) async {
    storage.values['auth'] = json.encode(_session());
    await pump(tester);
    expect(find.text('TELA PAIS'), findsOneWidget);
    expect(pais.codigo, isNull);
  });

  testWidgets('sessão salva com troca de senha pendente: troca de senha', (
    tester,
  ) async {
    storage.values['auth'] = json.encode(_session(mustChange: true));
    storage.values['pais'] = 'BR';
    await pump(tester);
    expect(find.text('Salvar nova senha'), findsOneWidget);
    expect(find.text('TELA HOME'), findsNothing);
  });

  testWidgets('login com e-mail e senha: sempre a escolha do país', (
    tester,
  ) async {
    storage.values['pais'] = 'BR';
    await pump(tester);
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();
    expect(find.text('TELA PAIS'), findsOneWidget);
    expect(find.text('TELA HOME'), findsNothing);
  });

  testWidgets('depois da troca obrigatória de senha: escolha do país', (
    tester,
  ) async {
    storage.values['auth'] = json.encode(_session(mustChange: true));
    await pump(tester);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Senha atual (provisória)'),
      'Prov@123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nova senha'),
      'Nova@1234',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirmar nova senha'),
      'Nova@1234',
    );
    await tester.tap(find.text('Salvar nova senha'));
    await tester.pumpAndSettle();
    expect(find.text('TELA PAIS'), findsOneWidget);
    expect(find.text('TELA HOME'), findsNothing);
  });
}
