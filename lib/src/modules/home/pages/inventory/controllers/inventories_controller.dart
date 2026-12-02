import 'package:flutter/material.dart';
import 'package:iveco_find/src/shared/enums/inventory_status.dart';
import 'package:iveco_find/src/shared/models/inventory_summary_model.dart';
import 'package:iveco_find/src/shared/models/location_model.dart';
import 'package:iveco_find/src/shared/models/pagination_model.dart';
import 'package:iveco_find/src/shared/repositories/inventory_repository.dart';
import 'package:iveco_find/src/shared/repositories/location_repository.dart';
import 'package:iveco_find/src/shared/utils/behaviour_page.dart';

/// Lista de Inventários (filtro por Localidade e status) e abertura de um novo.
class InventoriesController extends ChangeNotifier {
  final InventoryRepository repository;
  final LocationRepository locationRepository;

  InventoriesController({
    required this.repository,
    required this.locationRepository,
  });

  Behaviour behaviourPage = Behaviour.loading;
  PaginationModel? pagination;
  int currentPage = 1;

  /// Filtros; `null` = todos.
  String? locationId;
  InventoryStatus? status;

  /// Localidades ativas, para o filtro e para abrir um Inventário.
  List<LocationModel> locations = [];

  /// Abertura em andamento.
  bool opening = false;

  /// Descarta respostas de cargas mais antigas que chegam fora de ordem.
  int _seq = 0;

  List<InventorySummaryModel> get inventories =>
      pagination?.items.cast<InventorySummaryModel>() ?? const [];

  Future<void> init() async {
    await Future.wait([loadLocations(), load()]);
  }

  Future<void> loadLocations() async {
    final result = await locationRepository.getSelectableLocations();
    result.fold((_) {}, (r) {
      locations = r;
      notifyListeners();
    });
  }

  void setLocation(String? value) {
    locationId = value;
    currentPage = 1;
    load();
  }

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
      locationId: locationId,
      status: status,
    );
    if (seq != _seq) return;
    result.fold((_) => behaviourPage = Behaviour.error, (r) {
      pagination = r;
      behaviourPage = Behaviour.success;
    });
    notifyListeners();
  }

  /// Abre um Inventário da Localidade. Devolve o Inventário criado ou a mensagem de erro.
  Future<({InventorySummaryModel? inventory, String? error})> open(
    String locationId,
  ) async {
    opening = true;
    notifyListeners();
    final result = await repository.openInventory(locationId);
    opening = false;
    notifyListeners();
    return result.fold((l) => (inventory: null, error: l.message), (r) {
      load();
      return (inventory: r, error: null);
    });
  }
}
