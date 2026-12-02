import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iveco_find/src/modules/home/pages/inventory/controllers/inventory_details_controller.dart';
import 'package:iveco_find/src/modules/home/pages/inventory/pages/inventory_details_page.dart';

import '../helpers/localized_app.dart';
import 'fakes.dart';

Future<void> _pump(
  WidgetTester tester,
  FakeInventoryRepository repo, {
  bool canClose = false,
  FakeActiveRepository? actives,
  Locale locale = const Locale('pt'),
}) async {
  tester.view.physicalSize = const Size(900, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    localizedApp(
      locale: locale,
      home: InventoryDetailsPage(
        inventoryId: 'inv1',
        canClose: canClose,
        controller: InventoryDetailsController(
          repository: repo,
          activeRepository: actives ?? FakeActiveRepository(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _checkbox(String id) => find.descendant(
  of: find.byKey(ValueKey('inventory-item-$id')),
  matching: find.byType(Checkbox),
);

void main() {
  testWidgets(
    'aberto: progresso, itens por Setor e marcação com o nome de quem marcou',
    (tester) async {
      final repo = FakeInventoryRepository();
      await _pump(tester, repo);

      expect(tester.takeException(), isNull);
      expect(find.text('1 de 3 encontrados'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.text('Montagem (1/2)'), findsOneWidget);
      expect(find.text('Pintura (0/1)'), findsOneWidget);
      expect(find.textContaining('Encontrado por Maria'), findsOneWidget);
      expect(find.textContaining('Patrimônio PAT-2'), findsOneWidget);
      // OPERACIONAL: sem Encerrar/Cancelar.
      expect(find.text('Encerrar'), findsNothing);
      expect(find.text('Cancelar inventário'), findsNothing);
      expect(find.text('Adicionar encontrado fora do lugar'), findsOneWidget);

      await tester.tap(_checkbox('2'));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('mark 2'));
      expect(find.textContaining('Encontrado por Joao'), findsOneWidget);
      expect(find.text('2 de 3 encontrados'), findsOneWidget);

      await tester.tap(_checkbox('2'));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('unmark 2'));
      expect(find.textContaining('Encontrado por Joao'), findsNothing);
    },
  );

  testWidgets('filtro local por código, patrimônio ou nome', (tester) async {
    await _pump(tester, FakeInventoryRepository());
    await tester.enterText(
      find.byKey(const ValueKey('inventory-filter')),
      'compressor',
    );
    await tester.pump();
    expect(find.text('Compressor'), findsOneWidget);
    expect(find.text('Parafusadeira'), findsNothing);
    expect(find.text('Montagem (1/2)'), findsNothing);
  });

  testWidgets('Atualizar traz a marcação feita por outro Usuário', (
    tester,
  ) async {
    final repo = FakeInventoryRepository();
    await _pump(tester, repo);
    repo.user = 'Colega';
    await repo.markFound('inv1', '3');
    expect(find.textContaining('Encontrado por Colega'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('inventory-refresh')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Encontrado por Colega'), findsOneWidget);
  });

  testWidgets('adicionar encontrado fora do lugar pela busca de Ativos', (
    tester,
  ) async {
    final repo = FakeInventoryRepository();
    final actives = FakeActiveRepository();
    await _pump(tester, repo, actives: actives);

    await tester.tap(find.text('Adicionar encontrado fora do lugar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'note');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(actives.queries, ['note']);
    await tester.tap(find.text('Notebook'));
    await tester.pumpAndSettle();

    expect(repo.calls, contains('mark 9'));
    expect(find.text('Fora do lugar'), findsWidgets);
    expect(find.text('Almoxarifado (1/1)'), findsOneWidget);
  });

  testWidgets(
    'Encerrar confirma com as contagens e mostra só leitura com as Divergências',
    (tester) async {
      final repo = FakeInventoryRepository();
      await repo.markFound('inv1', '9'); // 1 de fora
      await _pump(tester, repo, canClose: true);

      await tester.tap(find.text('Encerrar'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('3 esperados, 1 encontrados e 1 fora do lugar.'),
        findsOneWidget,
      );
      expect(
        find.textContaining('2 serão registrados como não encontrados'),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(TextButton, 'Encerrar'));
      await tester.pumpAndSettle();

      expect(repo.calls, contains('close inv1'));
      expect(find.text('Divergências'), findsOneWidget);
      expect(find.text('Não encontrado'), findsNWidgets(2));
      expect(find.text('Fora do lugar'), findsWidgets);
      expect(find.text('Encerrar'), findsNothing);
      expect(find.text('Adicionar encontrado fora do lugar'), findsNothing);
      expect(find.byKey(const ValueKey('inventory-filter')), findsNothing);
      for (final cb in tester.widgetList<Checkbox>(find.byType(Checkbox))) {
        expect(cb.onChanged, isNull);
      }
    },
  );

  testWidgets('Voltar no diálogo de encerramento não encerra', (tester) async {
    final repo = FakeInventoryRepository();
    await _pump(tester, repo, canClose: true);
    await tester.tap(find.text('Encerrar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Voltar'));
    await tester.pumpAndSettle();
    expect(repo.calls, isNot(contains('close inv1')));
  });

  testWidgets('Cancelar com confirmação: só leitura e sem Divergências', (
    tester,
  ) async {
    final repo = FakeInventoryRepository();
    await _pump(tester, repo, canClose: true);

    await tester.tap(find.text('Cancelar inventário'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('sem divergências e somente leitura'),
      findsOneWidget,
    );
    await tester.tap(
      find.widgetWithText(TextButton, 'Cancelar inventário').last,
    );
    await tester.pumpAndSettle();

    expect(repo.calls, contains('cancel inv1'));
    expect(find.text('Cancelado'), findsOneWidget);
    expect(
      find.textContaining('Inventário cancelado: somente leitura'),
      findsOneWidget,
    );
    expect(find.text('Divergências'), findsNothing);
    expect(find.text('Não encontrado'), findsNothing);
    expect(find.text('Encerrar'), findsNothing);
    for (final cb in tester.widgetList<Checkbox>(find.byType(Checkbox))) {
      expect(cb.onChanged, isNull);
    }
  });

  testWidgets(
    'encerrado aberto por qualquer Usuário: resumo e Divergências, sem ações',
    (tester) async {
      final repo = FakeInventoryRepository()
        ..header = inventoryJson(status: 'ENCERRADO', esperados: 3, marcados: 1)
        ..items = [
          itemJson('1', encontradoPor: 'Maria'),
          itemJson('2', divergencia: 'NAO_ENCONTRADO'),
          itemJson('3', divergencia: 'NAO_ENCONTRADO'),
        ];
      await _pump(tester, repo, canClose: true);

      expect(find.text('Encerrado'), findsOneWidget);
      expect(find.textContaining('Encerrado por Gestor'), findsOneWidget);
      expect(find.text('Divergências'), findsOneWidget);
      expect(find.text('Não encontrado'), findsNWidgets(2));
      expect(find.text('Encerrar'), findsNothing);
      expect(find.text('Cancelar inventário'), findsNothing);
    },
  );

  testWidgets('em espanhol', (tester) async {
    await _pump(tester, FakeInventoryRepository(), locale: const Locale('es'));
    expect(find.text('1 de 3 encontrados'), findsOneWidget);
    expect(find.text('Agregar encontrado fuera de lugar'), findsOneWidget);
  });
}
