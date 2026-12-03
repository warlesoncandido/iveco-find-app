import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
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
import 'package:iveco_find/src/shared/utils/behaviour_page.dart';
import 'package:iveco_find/src/shared/utils/failure.dart';

/// Tela do Inventário geral: cabeçalho, uma página de itens (filtros na API),
/// marcação com o Setor encontrado e encerramento/cancelamento.
///
/// A lista pode ter dezenas de milhares de itens: o app só busca uma página.
/// Depois de marcar ou desmarcar, troca só aquele item na página e recarrega
/// só o cabeçalho. "Atualizar" recarrega o cabeçalho e a página atual, para ver
/// o que os outros Usuários marcaram (sem tempo real).
class InventoryDetailsController extends ChangeNotifier {
  final InventoryRepository repository;
  final ActiveRepository activeRepository;
  final LocationRepository locationRepository;
  final SectionRepository sectionRepository;

  InventoryDetailsController({
    required this.repository,
    required this.activeRepository,
    required this.locationRepository,
    required this.sectionRepository,
  });

  Behaviour behaviourPage = Behaviour.loading;
  String? inventoryId;
  InventorySummaryModel? inventory;
  PaginationModel? pagination;
  int currentPage = 1;

  /// Filtros (na API); `null`/vazio = todos.
  String? locationId;
  String? sectionId;
  InventoryItemSituation? situation;
  String query = '';

  /// Localidades ativas (filtro e seletor de Setor) e Setores da Localidade do filtro.
  List<LocationModel> locations = [];
  List<SectionModel> sections = [];

  /// Ativos com marcação/desmarcação em andamento.
  final Set<String> busy = {};

  /// Encerramento/cancelamento em andamento.
  bool actionLoading = false;

  /// Recarga em andamento (sem tirar a lista da tela).
  bool refreshing = false;

  int _seqHeader = 0;
  int _seqItems = 0;
  int _seqSections = 0;
  final Map<String, List<SectionModel>> _sectionsCache = {};

  List<InventoryItemModel> get items =>
      pagination?.items.cast<InventoryItemModel>() ?? const [];

  /// Itens da página agrupados pelo Setor esperado (`setor.id`), na ordem da API.
  Map<String, ({String name, List<InventoryItemModel> items})>
  get itemsBySection {
    final groups = <String, ({String name, List<InventoryItemModel> items})>{};
    for (final item in items) {
      groups
          .putIfAbsent(
            item.setor.id,
            () => (
              name: '${item.localidade.nome} / ${item.setor.nome}',
              items: <InventoryItemModel>[],
            ),
          )
          .items
          .add(item);
    }
    return groups;
  }

  /// Primeira carga: mostra o loading da tela inteira.
  Future<void> load(String id) async {
    inventoryId = id;
    inventory = null;
    pagination = null;
    currentPage = 1;
    locationId = null;
    sectionId = null;
    situation = null;
    query = '';
    sections = [];
    locations = [];
    // Setores criados durante a sessão passam a aparecer no seletor.
    _sectionsCache.clear();
    busy.clear();
    behaviourPage = Behaviour.loading;
    notifyListeners();
    loadLocations();
    await refresh();
  }

  Future<void> loadLocations() async {
    final result = await locationRepository.getSelectableLocations();
    result.fold((_) {}, (r) {
      locations = r;
      notifyListeners();
    });
  }

  /// Setores ativos da Localidade (com cache), para o filtro e o seletor.
  Future<List<SectionModel>> sectionsOf(String locationId) async {
    final cached = _sectionsCache[locationId];
    if (cached != null) return cached;
    final result = await sectionRepository.getSelectableSections(locationId);
    return result.fold((_) => const [], (r) => _sectionsCache[locationId] = r);
  }

  /// Localidades ativas para o seletor de Setor (carrega se ainda não veio).
  Future<List<LocationModel>> selectableLocations() async {
    if (locations.isEmpty) await loadLocations();
    return locations;
  }

  /// Recarrega o cabeçalho e a página atual. Com dados na tela, uma falha só
  /// devolve a mensagem.
  Future<String?> refresh() async {
    final id = inventoryId;
    if (id == null) return null;
    refreshing = true;
    notifyListeners();
    final results = await Future.wait([_loadHeader(id), _loadItems(id)]);
    refreshing = false;
    final failure = results[0] ?? results[1];
    if (failure != null &&
        (inventory == null ||
            pagination == null ||
            behaviourPage == Behaviour.loading)) {
      // Primeira carga incompleta (cabeçalho ou itens): erro, não loading eterno.
      behaviourPage = Behaviour.error;
    } else if (failure == null) {
      behaviourPage = Behaviour.success;
    }
    notifyListeners();
    return failure?.message;
  }

  /// Só o cabeçalho (contagens), depois de marcar ou desmarcar.
  Future<Failure?> _loadHeader(String id) async {
    final seq = ++_seqHeader;
    final result = await repository.getInventory(id);
    if (seq != _seqHeader) return null;
    return result.fold((l) => l, (r) {
      inventory = r;
      return null;
    });
  }

  /// Só a página atual, com os filtros.
  Future<Failure?> _loadItems(String id) async {
    final seq = ++_seqItems;
    final result = await repository.getItems(
      id,
      page: currentPage,
      locationId: locationId,
      sectionId: sectionId,
      situation: situation,
      query: query,
    );
    if (seq != _seqItems) return null;
    return result.fold((l) => l, (r) {
      pagination = r;
      return null;
    });
  }

  /// Recarrega só a página (troca de filtro ou de página).
  Future<String?> _reloadItems() async {
    final id = inventoryId;
    if (id == null) return null;
    refreshing = true;
    notifyListeners();
    final failure = await _loadItems(id);
    refreshing = false;
    notifyListeners();
    return failure?.message;
  }

  Future<String?> setPage(int page) {
    currentPage = page;
    return _reloadItems();
  }

  Future<String?> setLocationFilter(String? value) {
    locationId = value;
    sectionId = null;
    sections = [];
    currentPage = 1;
    final seq = ++_seqSections;
    if (value != null) {
      sectionsOf(value).then((r) {
        if (seq != _seqSections) return;
        sections = r;
        notifyListeners();
      });
    }
    return _reloadItems();
  }

  Future<String?> setSectionFilter(String? value) {
    sectionId = value;
    currentPage = 1;
    return _reloadItems();
  }

  Future<String?> setSituation(InventoryItemSituation? value) {
    situation = value;
    currentPage = 1;
    return _reloadItems();
  }

  Future<String?> setQuery(String value) {
    query = value.trim();
    currentPage = 1;
    return _reloadItems();
  }

  /// Toque no item: marca no Setor esperado ou desmarca.
  Future<String?> toggle(InventoryItemModel item) =>
      item.isFound ? unmark(item) : markFound(item.ativoId, item.setor.id);

  /// Marca o Ativo no Setor `sectionId` (esperado, outro, ou Ativo adicionado pela
  /// busca). Sem filtro de situação, troca só o item na página e recarrega só o
  /// cabeçalho; com ele, o item pode deixar de casar com o filtro, então
  /// recarrega também a página atual.
  Future<String?> markFound(String activeId, String sectionId) async {
    final id = inventoryId;
    if (id == null || busy.contains(activeId)) return null;
    busy.add(activeId);
    notifyListeners();
    final result = await repository.markFound(id, activeId, sectionId);
    busy.remove(activeId);
    var reloadPage = false;
    final error = result.fold((l) => l.message, (item) {
      // Ativo adicionado pela busca que não está nesta página: recarrega só a
      // página atual (ele pode ter entrado nela).
      reloadPage = situation != null || !_replace(item.ativoId, item);
      return null;
    });
    notifyListeners();
    await _afterChange(id, reloadPage: reloadPage);
    return error;
  }

  /// Desmarca: o item volta a pendente (o de fora da lista sai da página).
  Future<String?> unmark(InventoryItemModel item) async {
    final id = inventoryId;
    if (id == null || busy.contains(item.ativoId)) return null;
    busy.add(item.ativoId);
    notifyListeners();
    final result = await repository.unmarkFound(id, item.ativoId);
    busy.remove(item.ativoId);
    var reloadPage = false;
    final error = result.fold((l) => l.message, (_) {
      if (situation != null) {
        reloadPage = true;
      } else {
        _replace(item.ativoId, item.foraDaLista ? null : item.unmarked());
      }
      return null;
    });
    notifyListeners();
    await _afterChange(id, reloadPage: reloadPage);
    return error;
  }

  /// Depois de marcar/desmarcar: cabeçalho (e a página, se pedido); página que
  /// ficou vazia além da primeira volta para a última página existente.
  Future<void> _afterChange(String id, {required bool reloadPage}) async {
    await Future.wait([_loadHeader(id), if (reloadPage) _loadItems(id)]);
    final page = pagination;
    if (page != null && page.items.isEmpty && currentPage > 1) {
      final last = (page.total / page.maxPerPage).ceil();
      currentPage = last >= 1 && last < currentPage ? last : currentPage - 1;
      await _loadItems(id);
    }
    notifyListeners();
  }

  /// Troca (ou remove, com `null`) o item na página atual, sem recarregar a lista.
  /// Devolve `false` se o item não está na página.
  bool _replace(String activeId, InventoryItemModel? item) {
    final page = pagination;
    if (page == null) return false;
    final index = page.items.indexWhere(
      (i) => (i as InventoryItemModel).ativoId == activeId,
    );
    if (index < 0) return false;
    // Descarta cargas de página em andamento: chegariam com o item antigo.
    _seqItems++;
    final list = [...page.items];
    if (item == null) {
      list.removeAt(index);
    } else {
      list[index] = item;
    }
    pagination = PaginationModel(
      total: item == null ? page.total - 1 : page.total,
      page: page.page,
      maxPerPage: page.maxPerPage,
      items: list,
    );
    return true;
  }

  /// Busca de Ativos (`GET /ativos?q=`) para "Adicionar Ativo".
  Future<List<ActiveSummaryModel>> searchActives(String query) async {
    final result = await activeRepository.getActives(
      page: 1,
      query: query,
      pageSize: 20,
    );
    return result.fold(
      (_) => const [],
      (r) => r.items.cast<ActiveSummaryModel>(),
    );
  }

  Future<String?> close() => _finish(repository.close);

  Future<String?> cancel() => _finish(repository.cancel);

  Future<String?> _finish(
    Future<Either<Failure, InventorySummaryModel>> Function(String id) action,
  ) async {
    final id = inventoryId;
    if (id == null || actionLoading) return null;
    actionLoading = true;
    notifyListeners();
    final result = await action(id);
    actionLoading = false;
    final error = result.fold((l) => l.message, (_) => null);
    if (error == null) {
      // Encerrado: os pendentes viram "não encontrado"; o filtro de situação
      // muda de opções, então volta para "todas".
      situation = null;
      currentPage = 1;
    }
    await refresh();
    return error;
  }
}
