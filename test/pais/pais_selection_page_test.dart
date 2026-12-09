import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iveco_find/src/core/l10n/locale_controller.dart';
import 'package:iveco_find/src/core/pais/pais_controller.dart';
import 'package:iveco_find/src/modules/auth/pages/pais_selection_page.dart';
import 'package:iveco_find/src/shared/components/i_button.dart';
import 'package:iveco_find/src/shared/utils/failure.dart';

import '../helpers/localized_app.dart';
import '../user/fakes.dart';
import 'fakes.dart';

void main() {
  late FakeLocalStorage storage;
  late FakePaisRepository repository;
  late PaisController controller;
  late int selected;

  setUp(() {
    storage = FakeLocalStorage();
    repository = FakePaisRepository();
    selected = 0;
    L10n.locale = LocaleController.portugueseBrazil;
  });

  Future<void> pump(
    WidgetTester tester, {
    Locale locale = const Locale('pt'),
  }) async {
    controller = PaisController(storage: storage, repository: repository);
    await controller.load();
    await tester.pumpWidget(
      localizedApp(
        locale: locale,
        home: PaisSelectionPage(
          controller: controller,
          onSelected: () => selected++,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  String? groupValue(WidgetTester tester) => tester
      .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
      .groupValue;

  testWidgets(
    'primeiro login: lista os países sem pré-marcação; escolher AR entra',
    (tester) async {
      await pump(tester);
      expect(find.text('Onde você quer entrar?'), findsOneWidget);
      expect(find.text('Brasil'), findsOneWidget);
      expect(find.text('Argentina'), findsOneWidget);
      expect(groupValue(tester), isNull);

      // Sem escolha, "Entrar" não segue.
      await tester.tap(find.widgetWithText(IButton, 'Entrar'));
      await tester.pumpAndSettle();
      expect(selected, 0);

      await tester.tap(find.text('Argentina'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(IButton, 'Entrar'));
      await tester.pumpAndSettle();

      expect(selected, 1);
      expect(controller.codigo, 'AR');
      expect(storage.values['pais'], 'AR');
    },
  );

  testWidgets('login seguinte: o país salvo vem pré-marcado', (tester) async {
    storage.values['pais'] = 'BR';
    await pump(tester);
    expect(groupValue(tester), 'BR');

    await tester.tap(find.widgetWithText(IButton, 'Entrar'));
    await tester.pumpAndSettle();
    expect(selected, 1);
    expect(controller.codigo, 'BR');
  });

  testWidgets('país salvo fora de /paises não fica pré-marcado', (
    tester,
  ) async {
    storage.values['pais'] = 'AR';
    repository.paises = [brasil];
    await pump(tester);
    expect(find.text('Argentina'), findsNothing);
    expect(groupValue(tester), isNull);
  });

  testWidgets('/paises falha: mensagem e "Tentar de novo"; não entra na Home', (
    tester,
  ) async {
    repository.failure = Failure(message: 'Sem conexão');
    await pump(tester);
    expect(find.text('Sem conexão'), findsOneWidget);
    expect(find.text('Tentar de novo'), findsOneWidget);
    expect(find.text('Entrar'), findsNothing);
    expect(selected, 0);

    repository.failure = null;
    await tester.tap(find.text('Tentar de novo'));
    await tester.pumpAndSettle();
    expect(repository.calls, 2);
    expect(find.text('Brasil'), findsOneWidget);
    expect(find.text('Tentar de novo'), findsNothing);
  });

  testWidgets('em espanhol', (tester) async {
    await pump(tester, locale: const Locale('es'));
    expect(find.text('¿Dónde quieres entrar?'), findsOneWidget);
  });

  testWidgets('dois toques em Entrar: escolhe e segue uma vez só', (
    tester,
  ) async {
    storage.values['pais'] = 'BR';
    await pump(tester);
    final entrar = find.widgetWithText(IButton, 'Entrar');
    await tester.tap(entrar);
    await tester.tap(entrar);
    await tester.pumpAndSettle();
    expect(selected, 1);
    expect(tester.widget<IButton>(entrar).isDisabled, isTrue);
  });
}
