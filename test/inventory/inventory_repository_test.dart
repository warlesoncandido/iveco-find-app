import 'package:flutter_test/flutter_test.dart';
import 'package:iveco_find/src/shared/enums/inventory_status.dart';
import 'package:iveco_find/src/shared/models/inventory_item_model.dart';
import 'package:iveco_find/src/shared/models/inventory_summary_model.dart';
import 'package:iveco_find/src/shared/repositories/inventory_repository.dart';

import '../user/fakes.dart';
import 'fakes.dart';

void main() {
  late FakeClientDio dio;
  late InventoryRepository repository;

  setUp(() {
    dio = FakeClientDio();
    repository = InventoryRepository(dio: dio);
  });

  test('lista com filtro de status, sem Localidade', () async {
    dio.response = {
      'itens': [inventoryJson(encontrados: 1, foraDoLugar: 1)],
      'total': 1,
      'pagina': 2,
      'tamanhoPagina': 25,
    };
    final result = await repository.getInventories(
      page: 2,
      status: InventoryStatus.aberto,
    );
    final call = dio.calls.single;
    expect(call.method, 'GET');
    expect(call.path, '/api/v1/inventarios');
    expect(call.isAuth, isTrue);
    expect(call.queryParameters, {
      'pagina': 2,
      'tamanhoPagina': 25,
      'status': 'ABERTO',
    });
    final page = result.getOrElse(() => throw 'falhou');
    final inv = page.items.single as InventorySummaryModel;
    expect(inv.esperados, 3);
    expect(inv.encontrados, 1);
    expect(inv.foraDoLugar, 1);
    expect(inv.pendentes, 1);
    expect(inv.conferidos, 2);
    expect(inv.total, 3);
  });

  test('sem filtros não manda status', () async {
    dio.response = {'itens': [], 'total': 0, 'pagina': 1, 'tamanhoPagina': 25};
    await repository.getInventories(page: 1);
    expect(dio.calls.single.queryParameters, {
      'pagina': 1,
      'tamanhoPagina': 25,
    });
  });

  test('abrir: POST sem corpo', () async {
    dio.response = inventoryJson(id: 'novo');
    final result = await repository.openInventory();
    final call = dio.calls.single;
    expect(call.method, 'POST');
    expect(call.path, '/api/v1/inventarios');
    expect(call.data, isNull);
    expect(result.getOrElse(() => throw 'falhou').id, 'novo');
  });

  test('abrir com Inventário já aberto: mensagem traduzida e código', () async {
    dio.error = problemDetails(409, 'INVENTARIO_JA_ABERTO', 'texto da API');
    final failure = (await repository.openInventory()).swap().getOrElse(
      () => throw 'devia falhar',
    );
    expect(failure.code, 'INVENTARIO_JA_ABERTO');
    expect(failure.message, 'Já existe um inventário aberto.');
  });

  test('itens: uma página, com filtros na API', () async {
    dio.response = {
      'itens': [
        itemJson(
          'a',
          encontradoPor: 'Maria',
          setorEncontrado: 's-Almoxarifado',
          kit: {'id': 'k', 'codigoInterno': 'KIT-1', 'nome': 'Kit'},
        ),
        itemJson('b', divergencia: 'NAO_ENCONTRADO'),
      ],
      'total': 5000,
      'pagina': 3,
      'tamanhoPagina': 25,
    };
    final page = (await repository.getItems(
      'inv1',
      page: 3,
      locationId: 'l1',
      sectionId: 's-Montagem',
      situation: InventoryItemSituation.foraDoLugar,
      query: '  furadeira ',
    )).getOrElse(() => throw 'falhou');
    final call = dio.calls.single;
    expect(call.path, '/api/v1/inventarios/inv1/itens');
    expect(call.queryParameters, {
      'pagina': 3,
      'tamanhoPagina': 25,
      'localidadeId': 'l1',
      'setorId': 's-Montagem',
      'situacao': 'FORA_DO_LUGAR',
      'q': 'furadeira',
    });
    expect(page.total, 5000);
    expect(page.calculateTotalPages, 200);
    final items = page.items.cast<InventoryItemModel>();
    expect(items[0].encontradoPor!.nome, 'Maria');
    expect(items[0].kit!.codigoInterno, 'KIT-1');
    expect(items[0].isFound, isTrue);
    expect(items[0].situacao, InventoryItemSituation.foraDoLugar);
    expect(items[0].isOutOfPlace, isTrue);
    expect(items[0].setor.nome, 'Montagem');
    expect(items[0].setorEncontrado!.nome, 'Almoxarifado');
    expect(items[0].localidadeEncontrada!.nome, 'Betim');
    expect(items[1].divergencia, InventoryDivergence.naoEncontrado);
    expect(items[1].situacao, InventoryItemSituation.naoEncontrado);
  });

  test('itens sem filtros: só página e tamanho', () async {
    dio.response = {'itens': [], 'total': 0, 'pagina': 1, 'tamanhoPagina': 25};
    await repository.getItems('inv1', page: 1, query: '  ');
    expect(dio.calls.single.queryParameters, {
      'pagina': 1,
      'tamanhoPagina': 25,
    });
  });

  test(
    'marcar = PUT com setorId, desmarcar = DELETE, encerrar e cancelar = POST',
    () async {
      dio.response = itemJson('a', encontradoPor: 'Maria');
      await repository.markFound('inv1', 'a', 's-Pintura');
      expect(dio.calls.single.data, {'setorId': 's-Pintura'});
      dio.response = null;
      await repository.unmarkFound('inv1', 'a');
      dio.response = inventoryJson(status: 'ENCERRADO');
      await repository.close('inv1');
      dio.response = inventoryJson(status: 'CANCELADO');
      await repository.cancel('inv1');
      expect(dio.calls.map((c) => '${c.method} ${c.path}'), [
        'PUT /api/v1/inventarios/inv1/itens/a/encontrado',
        'DELETE /api/v1/inventarios/inv1/itens/a/encontrado',
        'POST /api/v1/inventarios/inv1/encerrar',
        'POST /api/v1/inventarios/inv1/cancelar',
      ]);
      expect(dio.calls.every((c) => c.isAuth), isTrue);
    },
  );

  test('marcar Ativo baixado: mensagem traduzida', () async {
    dio.error = problemDetails(422, 'ATIVO_INDISPONIVEL_INVENTARIO', 'x');
    final failure = (await repository.markFound(
      'inv1',
      'a',
      's-Montagem',
    )).swap().getOrElse(() => throw 'devia falhar');
    expect(
      failure.message,
      'Ativo excluído ou baixado não entra no inventário.',
    );
  });

  test(
    'marcar em Inventário encerrado: 409 com a mensagem traduzida',
    () async {
      dio.error = problemDetails(409, 'INVENTARIO_ENCERRADO', 'texto da API');
      final failure = (await repository.markFound(
        'inv1',
        'a',
        's-Montagem',
      )).swap().getOrElse(() => throw 'devia falhar');
      expect(failure.code, 'INVENTARIO_ENCERRADO');
      expect(failure.message, 'Este inventário já foi encerrado ou cancelado.');
    },
  );

  test('item desmarcado localmente volta a pendente', () {
    final item = InventoryItemModel.fromJson(
      itemJson('a', encontradoPor: 'Maria', setorEncontrado: 's-Pintura'),
    );
    final unmarked = item.unmarked();
    expect(unmarked.isFound, isFalse);
    expect(unmarked.situacao, InventoryItemSituation.pendente);
    expect(unmarked.setorEncontrado, isNull);
    expect(unmarked.encontradoPor, isNull);
    expect(unmarked.setor.id, 's-Montagem');
  });
}
