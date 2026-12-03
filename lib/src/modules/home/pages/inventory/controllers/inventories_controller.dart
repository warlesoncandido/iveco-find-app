import 'package:flutter/material.dart';
import 'package:iveco_find/src/shared/enums/inventory_status.dart';
import 'package:iveco_find/src/shared/models/inventory_summary_model.dart';
import 'package:iveco_find/src/shared/models/pagination_model.dart';
import 'package:iveco_find/src/shared/repositories/inventory_repository.dart';
import 'package:iveco_find/src/shared/utils/behaviour_page.dart';

/// Lista de Inventários (filtro por status) e abertura do Inventário geral.
class InventoriesController extends ChangeNotifier {
  final InventoryRepository repository;

  InventoriesController({required this.repository});

  Behaviour behaviourPage = Behaviour.loading;
  PaginationModel? pagination;
  int currentPage = 1;

  /// Filtro; `null` = todos.
  InventoryStatus? status;

  /// Abertura em andamento.
  bool opening = false;

  /// Descarta respostas de cargas mais antigas que chegam fora de ordem.
  int _seq = 0;

  List<InventorySummaryModel> get inventories =>
      pagination?.items.cast<InventorySummaryModel>() ?? const [];

  Future<void> init() => load();

  void setStatus(InventoryStatus? value) {
    status = value;
    currentPage = 1;
    load();
  }

  void setCurrentPage(int page) {
    currentPage = page;
    load();
  }

  Future<void> load() async {
    final seq = ++_seq;
    behaviourPage = Behaviour.loading;
    notifyListeners();
    final result = await repository.getInventories(
      page: currentPage,
      status: status,
    );
    if (seq != _seq) return;
    result.fold((_) => behaviourPage = Behaviour.error, (r) {
      pagination = r;
      behaviourPage = Behaviour.success;
    });
    notifyListeners();
  }

  /// Abre o Inventário geral. Devolve o Inventário criado ou a mensagem de erro
  /// (já existe um aberto: mensagem traduzida).
  Future<({InventorySummaryModel? inventory, String? error})> open() async {
    opening = true;
    notifyListeners();
    final result = await repository.openInventory();
    opening = false;
    notifyListeners();
    return result.fold((l) => (inventory: null, error: l.message), (r) {
      load();
      return (inventory: r, error: null);
    });
  }
}
