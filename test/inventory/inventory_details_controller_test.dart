import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iveco_find/src/modules/home/pages/inventory/controllers/inventory_details_controller.dart';
import 'package:iveco_find/src/shared/enums/inventory_status.dart';
import 'package:iveco_find/src/shared/models/pagination_model.dart';
import 'package:iveco_find/src/shared/utils/behaviour_page.dart';
import 'package:iveco_find/src/shared/utils/failure.dart';

import 'fakes.dart';

InventoryDetailsController _controller(
  FakeInventoryRepository repository, {
  FakeActiveRepository? actives,
}) => InventoryDetailsController(
  repository: repository,
  activeRepository: actives ?? FakeActiveRepository(),
  locationRepository: FakeLocationRepository(),
  sectionRepository: FakeSectionRepository(),
);

void main() {
  late FakeInventoryRepository repository;
  late FakeActiveRepository actives;
  late InventoryDetailsController controller;

  setUp(() async {
    repository = FakeInventoryRepository();
    actives = FakeActiveRepository();
    controller = _controller(repository, actives: actives);
    await controller.load('inv1');
  });

  test(
    'carrega cabeçalho e só a primeira página; agrupa por Setor esperado',
    () {
      expect(controller.behaviourPage, Behaviour.success);
      expect(controller.inventory!.esperados, 3);
      expect(repository.calls.where((c) => c.startsWith('items')), [
        'items inv1 page=1 loc=null sec=null sit=null q=',
      ]);
      final groups = controller.itemsBySection.values.toList();
      expect(groups.map((g) => g.name), [
        'Sete Lagoas / Montagem',
        'Sete Lagoas / Pintura',
      ]);
      expect(groups.first.items, hasLength(2));
      expect(controller.locations.map((l) => l.nome), ['Sete Lagoas', 'Betim']);
    },
  );

  test('lista grande: busca só uma página e pagina na API', () async {
    repository.items = [
      for (var i = 0; i < 20000; i++) itemJson('$i', setor: 's-Montagem'),
    ];
    repository.calls.clear();
    await controller.refresh();
    expect(controller.items, hasLength(25));
    expect(controller.pagination!.total, 20000);
    expect(controller.pagination!.calculateTotalPages, 800);

    await controller.setPage(3);
    expect(controller.currentPage, 3);
    expect(controller.items.first.ativoId, '50');
    expect(repository.calls.last, startsWith('items inv1 page=3'));
  });

  test('filtros vão para a API e voltam para a página 1', () async {
    controller.currentPage = 4;
    await controller.setLocationFilter('l1');
    expect(
      repository.calls.last,
      'items inv1 page=1 loc=l1 sec=null sit=null q=',
    );
    await Future<void>.delayed(Duration.zero);
    expect(controller.sections.map((s) => s.nome), ['Montagem', 'Pintura']);

    await controller.setSectionFilter('s-Pintura');
    expect(controller.items.map((i) => i.ativoId), ['3']);
    await controller.setSituation(InventoryItemSituation.pendente);
    await controller.setQuery('  compressor ');
    expect(
      repository.calls.last,
      'items inv1 page=1 loc=l1 sec=s-Pintura sit=PENDENTE q=compressor',
    );
    expect(controller.items.map((i) => i.ativoId), ['3']);

    // Trocar a Localidade limpa o Setor.
    await controller.setLocationFilter(null);
    expect(controller.sectionId, isNull);
    expect(controller.sections, isEmpty);
  });

  test(
    'marcar no Setor esperado troca só o item e recarrega só o cabeçalho',
    () async {
      repository.calls.clear();
      final pendente = controller.items.firstWhere((i) => i.ativoId == '2');
      expect(await controller.toggle(pendente), isNull);
      expect(repository.calls, ['mark 2 s-Montagem', 'get inv1']);
      final marcado = controller.items.firstWhere((i) => i.ativoId == '2');
      expect(marcado.encontradoPor!.nome, 'Joao');
      expect(marcado.situacao, InventoryItemSituation.encontrado);
      expect(controller.inventory!.encontrados, 2);
      expect(controller.busy, isEmpty);
    },
  );

  test(
    'marcado em outro Setor: desmarcar apaga o Setor encontrado e volta a pendente',
    () async {
      expect(await controller.markFound('2', 's-Almoxarifado'), isNull);
      final fora = controller.items.firstWhere((i) => i.ativoId == '2');
      expect(fora.situacao, InventoryItemSituation.foraDoLugar);
      expect(fora.setorEncontrado!.nome, 'Almoxarifado');
      expect(controller.inventory!.foraDoLugar, 1);

      repository.calls.clear();
      expect(await controller.toggle(fora), isNull);
      expect(repository.calls, ['unmark 2', 'get inv1']);
      final pendente = controller.items.firstWhere((i) => i.ativoId == '2');
      expect(pendente.situacao, InventoryItemSituation.pendente);
      expect(pendente.setorEncontrado, isNull);
      expect(pendente.isFound, isFalse);
      expect(controller.inventory!.foraDoLugar, 0);
    },
  );

  test(
    'com filtro de situação, marcar e desmarcar recarregam a página atual',
    () async {
      await controller.setSituation(InventoryItemSituation.pendente);
      expect(controller.items.map((i) => i.ativoId), ['2', '3']);

      repository.calls.clear();
      expect(await controller.toggle(controller.items.first), isNull);
      expect(repository.calls.first, 'mark 2 s-Montagem');
      expect(repository.calls.where((c) => c.startsWith('items')), [
        'items inv1 page=1 loc=null sec=null sit=PENDENTE q=',
      ]);
      // O item marcado sai da página e o total acompanha.
      expect(controller.items.map((i) => i.ativoId), ['3']);
      expect(controller.pagination!.total, 1);

      await controller.setSituation(InventoryItemSituation.encontrado);
      final marcado = controller.items.firstWhere((i) => i.ativoId == '2');
      expect(await controller.unmark(marcado), isNull);
      expect(controller.items.map((i) => i.ativoId), ['1']);
      expect(controller.pagination!.total, 1);
    },
  );

  test(
    'desmarcar o último item da última página volta para a página anterior',
    () async {
      repository.pageSize = 2;
      repository.items = [
        itemJson('1'),
        itemJson('2'),
        itemJson(
          '9',
          setor: 's-Almoxarifado',
          foraDaLista: true,
          encontradoPor: 'Maria',
        ),
      ];
      await controller.setPage(2);
      expect(controller.items.map((i) => i.ativoId), ['9']);

      expect(await controller.unmark(controller.items.single), isNull);
      expect(controller.currentPage, 1);
      expect(controller.items.map((i) => i.ativoId), ['1', '2']);
      expect(controller.pagination!.total, 2);
    },
  );

  test('encerrar com falha mantém o filtro de situação e a página', () async {
    repository.pageSize = 1;
    await controller.setSituation(InventoryItemSituation.pendente);
    await controller.setPage(2);
    repository.failNext = Failure(message: 'falhou');
    expect(await controller.close(), 'falhou');
    expect(controller.situation, InventoryItemSituation.pendente);
    expect(controller.currentPage, 2);
  });

  test(
    'atualizar mostra o que outro Usuário marcou, com o nome e o Setor encontrado',
    () async {
      repository.user = 'Colega';
      await repository.markFound('inv1', '3', 's-Montagem');
      expect(
        controller.items.firstWhere((i) => i.ativoId == '3').isFound,
        isFalse,
      );

      expect(await controller.refresh(), isNull);
      final item = controller.items.firstWhere((i) => i.ativoId == '3');
      expect(item.encontradoPor!.nome, 'Colega');
      expect(item.setorEncontrado!.nome, 'Montagem');
      expect(item.situacao, InventoryItemSituation.foraDoLugar);
    },
  );

  test('erro ao marcar devolve a mensagem e mantém a tela', () async {
    repository.failNext = Failure(
      message: 'Este inventário já foi encerrado ou cancelado.',
    );
    final error = await controller.toggle(controller.items[1]);
    expect(error, 'Este inventário já foi encerrado ou cancelado.');
    expect(controller.behaviourPage, Behaviour.success);
    expect(controller.items[1].isFound, isFalse);
  });

  test(
    'adicionar Ativo pela busca: marca no Setor escolhido e recarrega só a página',
    () async {
      final found = await controller.searchActives('note');
      expect(actives.queries, ['note']);
      expect(found.single.id, '9');

      repository.calls.clear();
      expect(await controller.markFound('9', 's-Almoxarifado'), isNull);
      expect(repository.calls.first, 'mark 9 s-Almoxarifado');
      expect(
        repository.calls.where((c) => c.startsWith('items')),
        hasLength(1),
      );
      final item = controller.items.firstWhere((i) => i.ativoId == '9');
      expect(item.foraDaLista, isTrue);
      expect(controller.inventory!.encontrados, 2);

      // Desmarcar o adicionado tira a linha.
      expect(await controller.unmark(item), isNull);
      expect(controller.items.any((i) => i.ativoId == '9'), isFalse);
    },
  );

  test('Setores do seletor vêm do repositório, com cache', () async {
    final sections = FakeSectionRepository();
    final c = InventoryDetailsController(
      repository: repository,
      activeRepository: actives,
      locationRepository: FakeLocationRepository(),
      sectionRepository: sections,
    );
    expect((await c.sectionsOf('l2')).map((s) => s.id), ['s-Almoxarifado']);
    await c.sectionsOf('l2');
    expect(sections.calls, ['l2']);
  });

  test(
    'encerrar grava as Divergências, limpa o filtro de situação e deixa só leitura',
    () async {
      await controller.setSituation(InventoryItemSituation.pendente);
      expect(await controller.close(), isNull);
      expect(controller.inventory!.status, InventoryStatus.encerrado);
      expect(controller.situation, isNull);
      await controller.setSituation(InventoryItemSituation.naoEncontrado);
      expect(controller.items.map((i) => i.ativoId), ['2', '3']);
      expect(controller.actionLoading, isFalse);
    },
  );

  test('cancelar: CANCELADO sem Divergências', () async {
    expect(await controller.cancel(), isNull);
    expect(controller.inventory!.status, InventoryStatus.cancelado);
    expect(controller.items.every((i) => i.divergencia == null), isTrue);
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
    'primeira carga: cabeçalho vem e itens falham → error, não loading',
    () async {
      final c = _controller(_ItemsFailRepository());
      await c.load('inv1');
      expect(c.inventory, isNotNull);
      expect(c.behaviourPage, Behaviour.error);
    },
  );
}

class _ItemsFailRepository extends FakeInventoryRepository {
  @override
  Future<Either<Failure, PaginationModel>> getItems(
    String id, {
    required int page,
    String? locationId,
    String? sectionId,
    InventoryItemSituation? situation,
    String? query,
  }) async => Left(Failure(message: 'falhou'));
}
