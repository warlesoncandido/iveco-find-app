import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iveco_find/src/modules/home/pages/inventory/controllers/inventory_details_controller.dart';
import 'package:iveco_find/src/modules/home/pages/inventory/pages/inventory_details_page.dart';
import 'package:iveco_find/src/shared/components/i_pagination.dart';

import '../helpers/localized_app.dart';
import 'fakes.dart';

Future<void> _pump(
  WidgetTester tester,
  FakeInventoryRepository repo, {
  bool canClose = false,
  FakeActiveRepository? actives,
  Locale locale = const Locale('pt'),
}) async {
  tester.view.physicalSize = const Size(1200, 2400);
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
          locationRepository: FakeLocationRepository(),
          sectionRepository: FakeSectionRepository(),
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

/// Escolhe Localidade e Setor no diálogo "Onde foi encontrado?" e confirma.
Future<void> _pickSection(
  WidgetTester tester, {
  required String location,
  required String section,
}) async {
  await tester.tap(find.byKey(const ValueKey('inventory-found-location')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(location).last);
  await tester.pumpAndSettle();
  await tester.tap(find.byType(DropdownButtonFormField<String>).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(section).last);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('inventory-found-confirm')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'aberto: progresso, itens por Localidade / Setor; toque marca no Setor esperado',
    (tester) async {
      final repo = FakeInventoryRepository();
      await _pump(tester, repo);

      expect(tester.takeException(), isNull);
      expect(find.text('1 de 3 conferidos'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.text('Sete Lagoas / Montagem'), findsOneWidget);
      expect(find.text('Sete Lagoas / Pintura'), findsOneWidget);
      expect(find.textContaining('Encontrado por Maria'), findsOneWidget);
      expect(find.textContaining('Patrimônio PAT-2'), findsOneWidget);
      // OPERACIONAL: sem Encerrar/Cancelar.
      expect(find.text('Encerrar'), findsNothing);
      expect(find.text('Cancelar inventário'), findsNothing);
      expect(find.text('Adicionar ativo'), findsOneWidget);

      repo.calls.clear();
      await tester.tap(_checkbox('2'));
      await tester.pumpAndSettle();
      // Só o item e o cabeçalho: a lista não é recarregada.
      expect(repo.calls, ['mark 2 s-Montagem', 'get inv1']);
      expect(find.textContaining('Encontrado por Joao'), findsOneWidget);
      expect(find.text('2 de 3 conferidos'), findsOneWidget);

      await tester.tap(_checkbox('2'));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('unmark 2'));
      expect(find.textContaining('Encontrado por Joao'), findsNothing);
    },
  );

  testWidgets(
    'Encontrado em outro Setor: escolhe Localidade → Setor; aparece o Setor encontrado',
    (tester) async {
      final repo = FakeInventoryRepository();
      await _pump(tester, repo);

      await tester.tap(find.byKey(const ValueKey('inventory-elsewhere-3')));
      await tester.pumpAndSettle();
      expect(find.text('Onde foi encontrado?'), findsOneWidget);
      await _pickSection(tester, location: 'Betim', section: 'Almoxarifado');

      expect(repo.calls, contains('mark 3 s-Almoxarifado'));
      expect(
        find.textContaining('Encontrado em Betim / Almoxarifado'),
        findsOneWidget,
      );
      expect(find.text('Fora do lugar'), findsWidgets);
    },
  );

  testWidgets('filtros e busca vão para a API', (tester) async {
    final repo = FakeInventoryRepository();
    await _pump(tester, repo);

    await tester.enterText(
      find.byKey(const ValueKey('inventory-filter')),
      'compressor',
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(repo.calls.last, contains('q=compressor'));
    expect(find.text('Compressor'), findsOneWidget);
    expect(find.text('Parafusadeira'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('inventory-filter-location')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sete Lagoas').last);
    await tester.pumpAndSettle();
    expect(repo.calls.last, contains('loc=l1'));
  });

  testWidgets('lista grande: paginação com uma página por vez', (tester) async {
    final repo = FakeInventoryRepository()
      ..items = [for (var i = 0; i < 2000; i++) itemJson('$i')];
    await _pump(tester, repo);
    expect(tester.takeException(), isNull);
    expect(find.byType(IPagination), findsOneWidget);
    Finder page(String n) =>
        find.descendant(of: find.byType(IPagination), matching: find.text(n));
    // 80 páginas: só a primeira, as vizinhas e a última aparecem.
    expect(page('80'), findsOneWidget);
    expect(page('40'), findsNothing);
    expect(find.byKey(const ValueKey('inventory-item-0')), findsOneWidget);

    await tester.tap(page('2'));
    await tester.pumpAndSettle();
    expect(repo.calls.last, startsWith('items inv1 page=2'));
    expect(find.byKey(const ValueKey('inventory-item-25')), findsOneWidget);
    expect(find.byKey(const ValueKey('inventory-item-0')), findsNothing);
  });

  testWidgets('Atualizar traz a marcação feita por outro Usuário', (
    tester,
  ) async {
    final repo = FakeInventoryRepository();
    await _pump(tester, repo);
    repo.user = 'Colega';
    await repo.markFound('inv1', '3', 's-Pintura');
    expect(find.textContaining('Encontrado por Colega'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('inventory-refresh')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Encontrado por Colega'), findsOneWidget);
  });

  testWidgets('Adicionar ativo: busca e pede o Setor onde foi encontrado', (
    tester,
  ) async {
    final repo = FakeInventoryRepository();
    final actives = FakeActiveRepository();
    await _pump(tester, repo, actives: actives);

    await tester.tap(find.text('Adicionar ativo'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'note');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(actives.queries, ['note']);
    await tester.tap(find.text('Notebook'));
    await tester.pumpAndSettle();

    // Já vem com a Localidade e o Setor atuais do Ativo.
    expect(find.text('Onde foi encontrado?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('inventory-found-confirm')));
    await tester.pumpAndSettle();

    expect(repo.calls, contains('mark 9 s-Almoxarifado'));
    expect(find.text('Betim / Almoxarifado'), findsOneWidget);
  });

  testWidgets(
    'Encerrar confirma com as contagens e deixa somente leitura com as Divergências',
    (tester) async {
      final repo = FakeInventoryRepository();
      await repo.markFound('inv1', '2', 's-Almoxarifado'); // 1 em outro Setor
      await _pump(tester, repo, canClose: true);

      await tester.tap(find.text('Encerrar'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          '3 itens: 1 encontrados no lugar e 1 em outro setor.',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('1 serão registrados como não encontrados'),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(TextButton, 'Encerrar'));
      await tester.pumpAndSettle();

      expect(repo.calls, contains('close inv1'));
      expect(find.text('Encerrado'), findsWidgets);
      expect(find.text('Não encontrado'), findsOneWidget);
      expect(find.text('Fora do lugar'), findsWidgets);
      expect(find.text('Encerrar'), findsNothing);
      expect(find.text('Adicionar ativo'), findsNothing);
      expect(find.byKey(const ValueKey('inventory-elsewhere-3')), findsNothing);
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
        ..header = inventoryJson(
          status: 'ENCERRADO',
          esperados: 3,
          encontrados: 1,
        )
        ..items = [
          itemJson('1', encontradoPor: 'Maria'),
          itemJson('2', divergencia: 'NAO_ENCONTRADO'),
          itemJson('3', divergencia: 'NAO_ENCONTRADO'),
        ];
      await _pump(tester, repo, canClose: true);

      expect(find.text('Encerrado'), findsOneWidget);
      expect(find.textContaining('Encerrado por Gestor'), findsOneWidget);
      expect(find.text('Não encontrados'), findsOneWidget);
      expect(find.text('Não encontrado'), findsNWidgets(2));
      expect(find.text('Encerrar'), findsNothing);
      expect(find.text('Cancelar inventário'), findsNothing);
    },
  );

  testWidgets('em espanhol', (tester) async {
    await _pump(tester, FakeInventoryRepository(), locale: const Locale('es'));
    expect(find.text('1 de 3 verificados'), findsOneWidget);
    expect(find.text('Agregar activo'), findsOneWidget);
  });
}
