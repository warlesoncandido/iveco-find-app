import 'package:dartz/dartz.dart';
import 'package:iveco_find/src/shared/enums/inventory_status.dart';
import 'package:iveco_find/src/shared/models/active_summary_model.dart';
import 'package:iveco_find/src/shared/models/inventory_item_model.dart';
import 'package:iveco_find/src/shared/models/inventory_summary_model.dart';
import 'package:iveco_find/src/shared/models/location_model.dart';
import 'package:iveco_find/src/shared/models/pagination_model.dart';
import 'package:iveco_find/src/shared/models/section_model.dart';
import 'package:iveco_find/src/shared/repositories/active_repository.dart';
import 'package:iveco_find/src/shared/repositories/inventory_repository.dart';
import 'package:iveco_find/src/shared/repositories/location_repository.dart';
import 'package:iveco_find/src/shared/repositories/section_repository.dart';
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
  int encontrados = 1,
  int foraDoLugar = 0,
  int? pendentes,
  String abertoEm = '2026-12-01T10:00:00.000Z',
}) => {
  'id': id,
  'status': status,
  'abertoPor': ref('u1', 'Maria'),
  'abertoEm': abertoEm,
  'encerradoPor': status == 'ABERTO' ? null : ref('u2', 'Gestor'),
  'encerradoEm': status == 'ABERTO' ? null : '2026-12-01T12:00:00.000Z',
  'esperados': esperados,
  'encontrados': encontrados,
  'foraDoLugar': foraDoLugar,
  'pendentes': pendentes ?? esperados - encontrados - foraDoLugar,
};

/// Setores conhecidos pelos fakes: id → (nome, Localidade).
const sectionsByLocation = {
  'l1': {'s-Montagem': 'Montagem', 's-Pintura': 'Pintura'},
  'l2': {'s-Almoxarifado': 'Almoxarifado'},
};
const _locationNames = {'l1': 'Sete Lagoas', 'l2': 'Betim'};

String _locationOf(String sectionId) => sectionsByLocation.entries
    .firstWhere(
      (e) => e.value.containsKey(sectionId),
      orElse: () => const MapEntry('l1', {}),
    )
    .key;

Map<String, dynamic> _sectionRef(String sectionId) {
  final loc = _locationOf(sectionId);
  return ref(sectionId, sectionsByLocation[loc]?[sectionId] ?? sectionId);
}

Map<String, dynamic> _locationRef(String sectionId) {
  final loc = _locationOf(sectionId);
  return ref(loc, _locationNames[loc]!);
}

/// Situação como a API calcula.
String situationOf(Map<String, dynamic> item) {
  if (item['divergencia'] == 'NAO_ENCONTRADO') return 'NAO_ENCONTRADO';
  if (item['encontradoEm'] == null) return 'PENDENTE';
  return (item['setorEncontrado'] as Map)['id'] == (item['setor'] as Map)['id']
      ? 'ENCONTRADO'
      : 'FORA_DO_LUGAR';
}

Map<String, dynamic> itemJson(
  String id, {
  String nome = 'Furadeira',
  String setor = 's-Montagem',
  String? patrimonio,
  bool foraDaLista = false,
  String? encontradoPor,
  String? setorEncontrado,
  String? divergencia,
  bool ehKit = false,
  Map<String, dynamic>? kit,
}) {
  final found = encontradoPor == null ? null : (setorEncontrado ?? setor);
  final item = <String, dynamic>{
    'ativoId': id,
    'codigoInterno': 'FER-$id',
    'nome': nome,
    'patrimonio': patrimonio,
    'ehKit': ehKit,
    'kit': kit,
    'localidade': _locationRef(setor),
    'setor': _sectionRef(setor),
    'foraDaLista': foraDaLista,
    'localidadeEncontrada': found == null ? null : _locationRef(found),
    'setorEncontrado': found == null ? null : _sectionRef(found),
    'encontradoPor': encontradoPor == null
        ? null
        : ref('u-$encontradoPor', encontradoPor),
    'encontradoEm': encontradoPor == null ? null : '2026-12-01T11:00:00.000Z',
    'divergencia': divergencia,
  };
  return {...item, 'situacao': situationOf(item)};
}

Map<String, dynamic> activeSummaryJson(String id, {String nome = 'Notebook'}) =>
    {
      'id': id,
      'codigoInterno': 'NOT-$id',
      'nome': nome,
      'status': 'DISPONIVEL',
      'tipoAtivo': ref('t1', 'Notebook'),
      'categoria': null,
      'setor': ref('s-Almoxarifado', 'Almoxarifado'),
      'localidade': ref('l2', 'Betim'),
      'responsavel': null,
      'ultimaMovimentacaoEm': '2026-11-01T10:00:00.000Z',
      'versao': 1,
    };

/// InventoryRepository falso com estado em memória que imita a API: um Inventário
/// (`header`) com seus itens; filtros e paginação de `getItems`; marcar,
/// desmarcar, encerrar e cancelar mudam o estado. `failNext` faz a próxima
/// chamada de escrita falhar.
class FakeInventoryRepository implements InventoryRepository {
  Map<String, dynamic> header = inventoryJson();
  List<Map<String, dynamic>> items = [
    itemJson('1', setor: 's-Montagem', encontradoPor: 'Maria'),
    itemJson(
      '2',
      setor: 's-Montagem',
      nome: 'Parafusadeira',
      patrimonio: 'PAT-2',
    ),
    itemJson('3', setor: 's-Pintura', nome: 'Compressor'),
  ];
  List<Map<String, dynamic>> inventories = [inventoryJson()];

  /// Itens por página (a API usa 25).
  int pageSize = 25;

  /// Quem "marca" nas chamadas deste fake.
  String user = 'Joao';
  Failure? failNext;
  Failure? readFailure;
  final calls = <String>[];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  Either<Failure, T>? _fail<T>() {
    final f = failNext;
    failNext = null;
    return f == null ? null : Left(f);
  }

  void _recount() {
    final situations = items.map(situationOf).toList();
    header = {
      ...header,
      'esperados': items.where((i) => i['foraDaLista'] != true).length,
      'encontrados': situations.where((s) => s == 'ENCONTRADO').length,
      'foraDoLugar': situations.where((s) => s == 'FORA_DO_LUGAR').length,
      'pendentes': items.where((i) => i['encontradoEm'] == null).length,
    };
  }

  @override
  Future<Either<Failure, PaginationModel>> getInventories({
    required int page,
    InventoryStatus? status,
  }) async {
    calls.add('list page=$page status=${status?.value}');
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
  Future<Either<Failure, InventorySummaryModel>> openInventory() async {
    calls.add('open');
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
  Future<Either<Failure, PaginationModel>> getItems(
    String id, {
    required int page,
    String? locationId,
    String? sectionId,
    InventoryItemSituation? situation,
    String? query,
  }) async {
    final q = query?.trim().toLowerCase() ?? '';
    calls.add(
      'items $id page=$page loc=$locationId sec=$sectionId '
      'sit=${situation?.value} q=$q',
    );
    if (readFailure != null) return Left(readFailure!);
    final filtered = items.where((i) {
      if (locationId != null && (i['localidade'] as Map)['id'] != locationId) {
        return false;
      }
      if (sectionId != null && (i['setor'] as Map)['id'] != sectionId) {
        return false;
      }
      if (situation != null && situationOf(i) != situation.value) return false;
      if (q.isNotEmpty) {
        final text =
            '${i['codigoInterno']} ${i['patrimonio'] ?? ''} ${i['nome']}'
                .toLowerCase();
        if (!text.contains(q)) return false;
      }
      return true;
    }).toList();
    final start = (page - 1) * pageSize;
    final slice = filtered.skip(start).take(pageSize);
    return Right(
      PaginationModel(
        total: filtered.length,
        page: page,
        maxPerPage: pageSize,
        items: slice.map(InventoryItemModel.fromJson).toList(),
      ),
    );
  }

  @override
  Future<Either<Failure, InventoryItemModel>> markFound(
    String id,
    String activeId,
    String sectionId,
  ) async {
    calls.add('mark $activeId $sectionId');
    final f = _fail<InventoryItemModel>();
    if (f != null) return f;
    final index = items.indexWhere((i) => i['ativoId'] == activeId);
    if (index < 0) {
      items.add(
        itemJson(
          activeId,
          setor: 's-Almoxarifado',
          foraDaLista: true,
          encontradoPor: user,
          setorEncontrado: sectionId,
        ),
      );
    } else if ((items[index]['setorEncontrado'] as Map?)?['id'] != sectionId) {
      final item = {
        ...items[index],
        'localidadeEncontrada': _locationRef(sectionId),
        'setorEncontrado': _sectionRef(sectionId),
        'encontradoPor': ref('u-$user', user),
        'encontradoEm': '2026-12-01T11:30:00.000Z',
      };
      items[index] = {...item, 'situacao': situationOf(item)};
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
        else if (i['foraDaLista'] != true)
          {
            ...i,
            'localidadeEncontrada': null,
            'setorEncontrado': null,
            'encontradoPor': null,
            'encontradoEm': null,
            'situacao': 'PENDENTE',
          },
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
        () {
          final s = situationOf(i);
          final item = {
            ...i,
            'divergencia': s == 'PENDENTE'
                ? 'NAO_ENCONTRADO'
                : s == 'FORA_DO_LUGAR'
                ? 'FORA_DO_LUGAR'
                : null,
          };
          return {...item, 'situacao': situationOf(item)};
        }(),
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

class FakeSectionRepository implements SectionRepository {
  final calls = <String>[];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Future<Either<Failure, List<SectionModel>>> getSelectableSections(
    String locationId,
  ) async {
    calls.add(locationId);
    return Right([
      for (final e in (sectionsByLocation[locationId] ?? const {}).entries)
        SectionModel(
          id: e.key,
          nome: e.value,
          ativo: true,
          criadoEm: DateTime.utc(2026),
          atualizadoEm: DateTime.utc(2026),
        ),
    ]);
  }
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
