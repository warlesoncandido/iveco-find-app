import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:iveco_find/src/shared/models/active_summary_model.dart';
import 'package:iveco_find/src/shared/models/inventory_item_model.dart';
import 'package:iveco_find/src/shared/models/inventory_summary_model.dart';
import 'package:iveco_find/src/shared/repositories/active_repository.dart';
import 'package:iveco_find/src/shared/repositories/inventory_repository.dart';
import 'package:iveco_find/src/shared/utils/behaviour_page.dart';
import 'package:iveco_find/src/shared/utils/failure.dart';

/// Tela do Inventário: cabeçalho, itens, marcação e encerramento/cancelamento.
///
/// Sem tempo real: a tela recarrega ao abrir, no botão "Atualizar" e depois de cada
/// ação, para ver também o que os outros Usuários marcaram.
class InventoryDetailsController extends ChangeNotifier {
  final InventoryRepository repository;
  final ActiveRepository activeRepository;

  InventoryDetailsController({
    required this.repository,
    required this.activeRepository,
  });

  Behaviour behaviourPage = Behaviour.loading;
  String? inventoryId;
  InventorySummaryModel? inventory;
  List<InventoryItemModel> items = [];

  /// Filtro local por código interno, patrimônio ou nome.
  String query = '';

  /// Ativos com marcação/desmarcação em andamento.
  final Set<String> busy = {};

  /// Encerramento/cancelamento em andamento.
  bool actionLoading = false;

  /// Recarga manual em andamento (sem tirar a lista da tela).
  bool refreshing = false;

  int _seq = 0;

  /// Itens que passam no filtro, na ordem da API (Setor, Código Interno).
  List<InventoryItemModel> get filteredItems =>
      items.where((i) => i.matches(query)).toList();

  /// Itens filtrados agrupados pelo Setor (`setor.id`; o nome é o título), na ordem da API.
  /// Setores homônimos (ex.: item de fora do lugar de outra Localidade) ficam separados.
  Map<String, ({String name, List<InventoryItemModel> items})>
  get itemsBySection {
    final groups = <String, ({String name, List<InventoryItemModel> items})>{};
    for (final item in filteredItems) {
      groups
          .putIfAbsent(
            item.setor.id,
            () => (name: item.setor.nome, items: <InventoryItemModel>[]),
          )
          .items
          .add(item);
    }
    return groups;
  }

  /// Divergências gravadas no encerramento.
  List<InventoryItemModel> get divergences =>
      items.where((i) => i.divergencia != null).toList();

  /// Primeira carga: mostra o loading da tela inteira.
  Future<void> load(String id) async {
    inventoryId = id;
    inventory = null;
    items = [];
    query = '';
    busy.clear();
    behaviourPage = Behaviour.loading;
    notifyListeners();
    await refresh();
  }

  /// Recarrega cabeçalho e itens. Com dados na tela, uma falha só devolve a mensagem.
  Future<String?> refresh() async {
    final id = inventoryId;
    if (id == null) return null;
    final seq = ++_seq;
    refreshing = true;
    notifyListeners();
    final headerFuture = repository.getInventory(id);
    final itemsFuture = repository.getItems(id);
    final header = await headerFuture;
    final list = await itemsFuture;
    if (seq != _seq) return null;
    refreshing = false;

    Failure? failure;
    header.fold((l) => failure = l, (r) => inventory = r);
    list.fold((l) => failure ??= l, (r) => items = r);
    if (failure != null &&
        (inventory == null || behaviourPage == Behaviour.loading)) {
      // Primeira carga incompleta (cabeçalho ou itens): erro, não loading eterno.
      behaviourPage = Behaviour.error;
    } else if (failure == null) {
      behaviourPage = Behaviour.success;
    }
    notifyListeners();
    return failure?.message;
  }

  void setQuery(String value) {
    query = value;
    notifyListeners();
  }

  /// Marca ou desmarca o item e recarrega. Devolve a mensagem de erro, se houver.
  Future<String?> toggle(InventoryItemModel item) async {
    final id = inventoryId;
    if (id == null || busy.contains(item.ativoId)) return null;
    busy.add(item.ativoId);
    notifyListeners();
    final result = item.isFound
        ? await repository.unmarkFound(id, item.ativoId)
        : (await repository.markFound(id, item.ativoId)).map((_) => true);
    busy.remove(item.ativoId);
    final error = result.fold((l) => l.message, (_) => null);
    await refresh();
    return error;
  }

  /// Marca um Ativo achado pela busca: fora da lista esperada, entra como fora do lugar.
  Future<String?> addOutOfPlace(String activeId) async {
    final id = inventoryId;
    if (id == null) return null;
    busy.add(activeId);
    notifyListeners();
    final result = await repository.markFound(id, activeId);
    busy.remove(activeId);
    final error = result.fold((l) => l.message, (_) => null);
    await refresh();
    return error;
  }

  /// Busca de Ativos (`GET /ativos?q=`) para adicionar um encontrado fora do lugar.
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
    await refresh();
    return error;
  }
}
