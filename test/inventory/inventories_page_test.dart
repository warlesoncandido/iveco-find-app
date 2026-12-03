import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iveco_find/src/modules/home/pages/inventory/controllers/inventories_controller.dart';
import 'package:iveco_find/src/modules/home/pages/inventory/pages/inventories_page.dart';
import 'package:iveco_find/src/shared/utils/failure.dart';

import '../helpers/localized_app.dart';
import 'fakes.dart';

void main() {
  late FakeInventoryRepository repo;
  late List<String> opened;

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    opened = [];
    await tester.pumpWidget(
      localizedApp(
        home: InventoriesPage(
          controller: InventoriesController(repository: repo),
          onOpenDetails: (context, id) async => opened.add(id),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() => repo = FakeInventoryRepository());

  testWidgets('lista os Inventários com status e progresso, sem Localidade', (
    tester,
  ) async {
    await pump(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Inventários'), findsOneWidget);
    expect(find.textContaining('Inventário de '), findsOneWidget);
    expect(find.text('Aberto'), findsOneWidget);
    expect(find.textContaining('1 de 3 conferidos'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('inventory-filter-location')),
      findsNothing,
    );

    await tester.tap(find.textContaining('Inventário de '));
    await tester.pumpAndSettle();
    expect(opened, ['inv1']);
  });

  testWidgets('lista vazia', (tester) async {
    repo.inventories = [];
    await pump(tester);
    expect(find.text('Nenhum inventário encontrado'), findsOneWidget);
  });

  testWidgets(
    'Abrir inventário: confirma, sem escolher Localidade, e vai para a tela dele',
    (tester) async {
      await pump(tester);
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      expect(find.textContaining('com todos os ativos'), findsOneWidget);
      expect(find.byType(DropdownButtonFormField<String>), findsNothing);
      await tester.tap(find.byKey(const ValueKey('inventory-open-confirm')));
      await tester.pumpAndSettle();

      expect(repo.calls, contains('open'));
      expect(opened, ['novo']);
      expect(find.text('Inventário aberto!'), findsOneWidget);
    },
  );

  testWidgets('Cancelar a confirmação não abre', (tester) async {
    await pump(tester);
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(repo.calls, isNot(contains('open')));
    expect(opened, isEmpty);
  });

  testWidgets('Abrir com Inventário já aberto mostra a mensagem traduzida', (
    tester,
  ) async {
    await pump(tester);
    repo.failNext = Failure(
      message: 'Já existe um inventário aberto.',
      code: 'INVENTARIO_JA_ABERTO',
    );
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('inventory-open-confirm')));
    await tester.pumpAndSettle();

    expect(opened, isEmpty);
    expect(find.text('Já existe um inventário aberto.'), findsOneWidget);
  });
}
