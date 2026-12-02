import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iveco_find/src/modules/home/pages/inventory/controllers/inventory_details_controller.dart';
import 'package:iveco_find/src/shared/enums/inventory_status.dart';
import 'package:iveco_find/src/shared/models/inventory_item_model.dart';
import 'package:iveco_find/src/shared/utils/behaviour_page.dart';
import 'package:iveco_find/src/shared/utils/failure.dart';

import 'fakes.dart';

void main() {
  late FakeInventoryRepository repository;
  late FakeActiveRepository actives;
  late InventoryDetailsController controller;

  setUp(() async {
    repository = FakeInventoryRepository();
    actives = FakeActiveRepository();
    controller = InventoryDetailsController(
      repository: repository,
      activeRepository: actives,
    );
    await controller.load('inv1');
  });

  test('carrega cabeçalho e itens; agrupa por Setor na ordem da API', () {
    expect(controller.behaviourPage, Behaviour.success);
    expect(controller.inventory!.esperados, 3);
    final groups = controller.itemsBySection.values.toList();
    expect(groups.map((g) => g.name), ['Montagem', 'Pintura']);
    expect(groups.first.items, hasLength(2));
  });

  test('filtro local por código, patrimônio ou nome', () {
    controller.setQuery('pat-2');
    expect(controller.filteredItems.map((i) => i.ativoId), ['2']);
    controller.setQuery('compressor');
    expect(controller.filteredItems.map((i) => i.ativoId), ['3']);
    controller.setQuery('FER-1');
    expect(controller.filteredItems.map((i) => i.ativoId), ['1']);
    controller.setQuery('');
    expect(controller.filteredItems, hasLength(3));
  });

  test('marcar e desmarcar recarregam a tela depois da ação', () async {
    final pendente = controller.items.firstWhere((i) => i.ativoId == '2');
    expect(await controller.toggle(pendente), isNull);
    expect(repository.calls.sublist(repository.calls.length - 3), [
      'mark 2',
      'get inv1',
      'items inv1',
    ]);
    final marcado = controller.items.firstWhere((i) => i.ativoId == '2');
    expect(marcado.encontradoPor!.nome, 'Joao');
    expect(controller.inventory!.marcados, 2);

    expect(await controller.toggle(marcado), isNull);
    expect(
      controller.items.firstWhere((i) => i.ativoId == '2').isFound,
      isFalse,
    );
    expect(controller.busy, isEmpty);
  });

  test(
    'atualizar mostra o que outro Usuário marcou, com o nome dele',
    () async {
      repository.user = 'Colega';
      await repository.markFound('inv1', '3');
      expect(
        controller.items.firstWhere((i) => i.ativoId == '3').isFound,
        isFalse,
      );

      expect(await controller.refresh(), isNull);
      final item = controller.items.firstWhere((i) => i.ativoId == '3');
      expect(item.encontradoPor!.nome, 'Colega');
    },
  );

  test('erro ao marcar devolve a mensagem e mantém a tela', () async {
    repository.failNext = Failure(
      message: 'Este inventário já foi encerrado ou cancelado.',
    );
    final error = await controller.toggle(controller.items[1]);
    expect(error, 'Este inventário já foi encerrado ou cancelado.');
    expect(controller.behaviourPage, Behaviour.success);
  });

  test('adicionar encontrado fora do lugar pela busca de Ativos', () async {
    final found = await controller.searchActives('note');
    expect(actives.queries, ['note']);
    expect(found.single.id, '9');

    expect(await controller.addOutOfPlace('9'), isNull);
    final item = controller.items.firstWhere((i) => i.ativoId == '9');
    expect(item.foraDoLugar, isTrue);
    expect(controller.inventory!.foraDoLugar, 1);
  });

  test('encerrar grava as Divergências e deixa somente leitura', () async {
    expect(await controller.close(), isNull);
    expect(controller.inventory!.status, InventoryStatus.encerrado);
    expect(controller.divergences.map((i) => i.ativoId), ['2', '3']);
    expect(controller.actionLoading, isFalse);
  });

  test('cancelar: CANCELADO sem Divergências', () async {
    expect(await controller.cancel(), isNull);
    expect(controller.inventory!.status, InventoryStatus.cancelado);
    expect(controller.divergences, isEmpty);
  });

  test(
    'falha na primeira carga → error; com dados, a recarga só devolve a mensagem',
    () async {
      repository.readFailure = Failure(message: 'falhou');
      expect(await controller.refresh(), 'falhou');
      expect(controller.behaviourPage, Behaviour.success);

      await controller.load('inv1');
      expect(controller.behaviourPage, Behaviour.error);
    },
  );

  test(
    'Setores homônimos (ids diferentes) ficam em grupos separados',
    () async {
      repository.items = [
        itemJson('1', setor: 'Montagem'),
        {
          ...itemJson('2', foraDoLugar: true, encontradoPor: 'Maria'),
          'setor': ref('outro-setor', 'Montagem'),
        },
      ];
      await controller.refresh();
      final groups = controller.itemsBySection;
      expect(groups.keys, ['s-Montagem', 'outro-setor']);
      expect(groups.values.map((g) => g.name), ['Montagem', 'Montagem']);
      expect(groups.values.map((g) => g.items.length), [1, 1]);
    },
  );

  test(
    'primeira carga: cabeçalho vem e itens falham → error, não loading',
    () async {
      final repo = _ItemsFailRepository();
      final c = InventoryDetailsController(
        repository: repo,
        activeRepository: actives,
      );
      await c.load('inv1');
      expect(c.inventory, isNotNull);
      expect(c.behaviourPage, Behaviour.error);
    },
  );
}

class _ItemsFailRepository extends FakeInventoryRepository {
  @override
  Future<Either<Failure, List<InventoryItemModel>>> getItems(String id) async =>
      Left(Failure(message: 'falhou'));
}
