import 'package:flutter_test/flutter_test.dart';
import 'package:iveco_find/src/shared/enums/inventory_status.dart';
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

  test('lista com filtros de Localidade e status', () async {
    dio.response = {
      'itens': [inventoryJson()],
      'total': 1,
      'pagina': 2,
      'tamanhoPagina': 25,
    };
    final result = await repository.getInventories(
      page: 2,
      locationId: 'l1',
      status: InventoryStatus.aberto,
    );
    final call = dio.calls.single;
    expect(call.method, 'GET');
    expect(call.path, '/api/v1/inventarios');
    expect(call.isAuth, isTrue);
    expect(call.queryParameters, {
      'pagina': 2,
      'tamanhoPagina': 25,
      'localidadeId': 'l1',
      'status': 'ABERTO',
    });
    final page = result.getOrElse(() => throw 'falhou');
    final inv = page.items.single as InventorySummaryModel;
    expect(inv.localidade.nome, 'Sete Lagoas');
    expect(inv.pendentes, 2);
  });

  test('sem filtros não manda localidadeId nem status', () async {
    dio.response = {'itens': [], 'total': 0, 'pagina': 1, 'tamanhoPagina': 25};
    await repository.getInventories(page: 1);
    expect(dio.calls.single.queryParameters, {
      'pagina': 1,
      'tamanhoPagina': 25,
    });
  });

  test('abrir: POST com localidadeId', () async {
    dio.response = inventoryJson(id: 'novo');
    final result = await repository.openInventory('l1');
    final call = dio.calls.single;
    expect(call.method, 'POST');
    expect(call.path, '/api/v1/inventarios');
    expect(call.data, {'localidadeId': 'l1'});
    expect(result.getOrElse(() => throw 'falhou').id, 'novo');
  });

  test('abrir com Inventário já aberto: mensagem traduzida e código', () async {
    dio.error = problemDetails(409, 'INVENTARIO_JA_ABERTO', 'texto da API');
    final failure = (await repository.openInventory(
      'l1',
    )).swap().getOrElse(() => throw 'devia falhar');
    expect(failure.code, 'INVENTARIO_JA_ABERTO');
    expect(failure.message, 'Já existe um inventário aberto nesta localidade.');
  });

  test('itens: parse com Kit, marcação e Divergência', () async {
    dio.response = [
      itemJson(
        'a',
        encontradoPor: 'Maria',
        kit: {'id': 'k', 'codigoInterno': 'KIT-1', 'nome': 'Kit'},
      ),
      itemJson('b', divergencia: 'NAO_ENCONTRADO'),
    ];
    final items = (await repository.getItems(
      'inv1',
    )).getOrElse(() => throw 'falhou');
    expect(dio.calls.single.path, '/api/v1/inventarios/inv1/itens');
    expect(items[0].encontradoPor!.nome, 'Maria');
    expect(items[0].kit!.codigoInterno, 'KIT-1');
    expect(items[0].isFound, isTrue);
    expect(items[1].divergencia, InventoryDivergence.naoEncontrado);
  });

  test(
    'marcar = PUT, desmarcar = DELETE, encerrar e cancelar = POST',
    () async {
      dio.response = itemJson('a', encontradoPor: 'Maria');
      await repository.markFound('inv1', 'a');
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
      )).swap().getOrElse(() => throw 'devia falhar');
      expect(failure.code, 'INVENTARIO_ENCERRADO');
      expect(failure.message, 'Este inventário já foi encerrado ou cancelado.');
    },
  );
}
