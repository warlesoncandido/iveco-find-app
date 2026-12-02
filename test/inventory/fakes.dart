import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:iveco_find/src/shared/enums/inventory_status.dart';
import 'package:iveco_find/src/shared/models/active_summary_model.dart';
import 'package:iveco_find/src/shared/models/inventory_item_model.dart';
import 'package:iveco_find/src/shared/models/inventory_summary_model.dart';
import 'package:iveco_find/src/shared/models/location_model.dart';
import 'package:iveco_find/src/shared/models/pagination_model.dart';
import 'package:iveco_find/src/shared/repositories/active_repository.dart';
import 'package:iveco_find/src/shared/repositories/inventory_repository.dart';
import 'package:iveco_find/src/shared/repositories/location_repository.dart';
import 'package:iveco_find/src/shared/utils/failure.dart';

Map<String, dynamic> ref(String id, String nome) => {
  'id': id,
  'nome': nome,
  'ativo': true,
};

Map<String, dynamic> inventoryJson({
  String id = 'inv1',
  String status = 'ABERTO',
  int esperados = 3,
  int marcados = 1,
  int foraDoLugar = 0,
  String localidade = 'Sete Lagoas',
}) => {
  'id': id,
  'localidade': ref('l1', localidade),
  'status': status,
  'abertoPor': ref('u1', 'Maria'),
  'abertoEm': '2026-12-01T10:00:00.000Z',
  'encerradoPor': status == 'ABERTO' ? null : ref('u2', 'Gestor'),
  'encerradoEm': status == 'ABERTO' ? null : '2026-12-01T12:00:00.000Z',
  'esperados': esperados,
  'marcados': marcados,
  'foraDoLugar': foraDoLugar,
};

Map<String, dynamic> itemJson(
  String id, {
  String nome = 'Furadeira',
  String setor = 'Montagem',
  String? patrimonio,
  bool foraDoLugar = false,
  String? encontradoPor,
  String? divergencia,
  bool ehKit = false,
  Map<String, dynamic>? kit,
}) => {
  'ativoId': id,
  'codigoInterno': 'FER-$id',
  'nome': nome,
  'patrimonio': patrimonio,
  'ehKit': ehKit,
  'kit': kit,
  'setor': ref('s-$setor', setor),
  'foraDoLugar': foraDoLugar,
  'encontradoPor': encontradoPor == null
      ? null
      : ref('u-$encontradoPor', encontradoPor),
  'encontradoEm': encontradoPor == null ? null : '2026-12-01T11:00:00.000Z',
  'divergencia': divergencia,
};

Map<String, dynamic> activeSummaryJson(String id, {String nome = 'Notebook'}) =>
    {
      'id': id,
      'codigoInterno': 'NOT-$id',
      'nome': nome,
      'status': 'DISPONIVEL',
      'tipoAtivo': ref('t1', 'Notebook'),
      'categoria': null,
      'setor': ref('s9', 'Almoxarifado'),
      'localidade': ref('l9', 'Betim'),
      'responsavel': null,
      'ultimaMovimentacaoEm': '2026-11-01T10:00:00.000Z',
      'versao': 1,
    };

/// InventoryRepository falso com estado em memória que imita a API: um Inventário
/// (`header`) com seus itens; marcar, desmarcar, encerrar e cancelar mudam o estado.
/// `failNext` faz a próxima chamada de escrita falhar.
class FakeInventoryRepository implements InventoryRepository {
  Map<String, dynamic> header = inventoryJson();
  List<Map<String, dynamic>> items = [
    itemJson('1', setor: 'Montagem', encontradoPor: 'Maria'),
    itemJson(
      '2',
      setor: 'Montagem',
      nome: 'Parafusadeira',
      patrimonio: 'PAT-2',
    ),
    itemJson('3', setor: 'Pintura', nome: 'Compressor'),
  ];
  List<Map<String, dynamic>> inventories = [inventoryJson()];

  /// Quem "marca" nas chamadas deste fake.
  String user = 'Joao';
  Failure? failNext;
  Failure? readFailure;
  final calls = <String>[];

  /// Se definido, `getItems` espera por ele (para testar o estado "ocupado").
  Completer<void>? itemsGate;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  Either<Failure, T>? _fail<T>() {
    final f = failNext;
    failNext = null;
    return f == null ? null : Left(f);
  }

  void _recount() {
    header = {
      ...header,
      'esperados': items.where((i) => i['foraDoLugar'] != true).length,
      'marcados': items
          .where((i) => i['foraDoLugar'] != true && i['encontradoEm'] != null)
          .length,
      'foraDoLugar': items.where((i) => i['foraDoLugar'] == true).length,
    };
  }

  @override
  Future<Either<Failure, PaginationModel>> getInventories({
    required int page,
    String? locationId,
    InventoryStatus? status,
  }) async {
    calls.add('list page=$page loc=$locationId status=${status?.value}');
    if (readFailure != null) return Left(readFailure!);
    final list = inventories
        .where((i) => status == null || i['status'] == status.value)
        .map(InventorySummaryModel.fromJson)
        .toList();
    return Right(
      PaginationModel(
        total: list.length,
        page: page,
        maxPerPage: 25,
        items: list,
      ),
    );
  }

  @override
  Future<Either<Failure, InventorySummaryModel>> openInventory(
    String locationId,
  ) async {
    calls.add('open $locationId');
    final f = _fail<InventorySummaryModel>();
    if (f != null) return f;
    final created = inventoryJson(id: 'novo');
    inventories = [created, ...inventories];
    return Right(InventorySummaryModel.fromJson(created));
  }

  @override
  Future<Either<Failure, InventorySummaryModel>> getInventory(String id) async {
    calls.add('get $id');
    if (readFailure != null) return Left(readFailure!);
    return Right(InventorySummaryModel.fromJson(header));
  }

  @override
  Future<Either<Failure, List<InventoryItemModel>>> getItems(String id) async {
    calls.add('items $id');
    final gate = itemsGate;
    if (gate != null) await gate.future;
    if (readFailure != null) return Left(readFailure!);
    return Right(items.map(InventoryItemModel.fromJson).toList());
  }

  @override
  Future<Either<Failure, InventoryItemModel>> markFound(
    String id,
    String activeId,
  ) async {
    calls.add('mark $activeId');
    final f = _fail<InventoryItemModel>();
    if (f != null) return f;
    final index = items.indexWhere((i) => i['ativoId'] == activeId);
    if (index < 0) {
      items.add(
        itemJson(
          activeId,
          setor: 'Almoxarifado',
          foraDoLugar: true,
          encontradoPor: user,
        ),
      );
    } else if (items[index]['encontradoEm'] == null) {
      items[index] = {
        ...items[index],
        'encontradoPor': ref('u-$user', user),
        'encontradoEm': '2026-12-01T11:30:00.000Z',
      };
    }
    _recount();
    return Right(
      InventoryItemModel.fromJson(
        items.firstWhere((i) => i['ativoId'] == activeId),
      ),
    );
  }

  @override
  Future<Either<Failure, bool>> unmarkFound(String id, String activeId) async {
    calls.add('unmark $activeId');
    final f = _fail<bool>();
    if (f != null) return f;
    items = [
      for (final i in items)
        if (i['ativoId'] != activeId)
          i
        else if (i['foraDoLugar'] != true)
          {...i, 'encontradoPor': null, 'encontradoEm': null},
    ];
    _recount();
    return const Right(true);
  }

  @override
  Future<Either<Failure, InventorySummaryModel>> close(String id) async {
    calls.add('close $id');
    final f = _fail<InventorySummaryModel>();
    if (f != null) return f;
    items = [
      for (final i in items)
        {
          ...i,
          'divergencia': i['foraDoLugar'] == true
              ? 'FORA_DO_LUGAR'
              : i['encontradoEm'] == null
              ? 'NAO_ENCONTRADO'
              : null,
        },
    ];
    header = {
      ...header,
      'status': 'ENCERRADO',
      'encerradoPor': ref('u2', 'Gestor'),
      'encerradoEm': '2026-12-01T12:00:00.000Z',
    };
    return Right(InventorySummaryModel.fromJson(header));
  }

  @override
  Future<Either<Failure, InventorySummaryModel>> cancel(String id) async {
    calls.add('cancel $id');
    final f = _fail<InventorySummaryModel>();
    if (f != null) return f;
    header = {
      ...header,
      'status': 'CANCELADO',
      'encerradoPor': ref('u2', 'Gestor'),
      'encerradoEm': '2026-12-01T12:00:00.000Z',
    };
    return Right(InventorySummaryModel.fromJson(header));
  }
}

class FakeLocationRepository implements LocationRepository {
  List<LocationModel> locations = [
    LocationModel(
      id: 'l1',
      nome: 'Sete Lagoas',
      ativo: true,
      criadoEm: DateTime.utc(2026),
      atualizadoEm: DateTime.utc(2026),
    ),
    LocationModel(
      id: 'l2',
      nome: 'Betim',
      ativo: true,
      criadoEm: DateTime.utc(2026),
      atualizadoEm: DateTime.utc(2026),
    ),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Future<Either<Failure, List<LocationModel>>> getSelectableLocations() async =>
      Right(locations);
}

class FakeActiveRepository implements ActiveRepository {
  final queries = <String>[];
  List<Map<String, dynamic>> results = [activeSummaryJson('9')];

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
    final list = results.map(ActiveSummaryModel.fromJson).toList();
    return Right(
      PaginationModel(
        total: list.length,
        page: page,
        maxPerPage: pageSize,
        items: list,
      ),
    );
  }
}
