import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:iveco_find/l10n/app_localizations.dart';
import 'package:iveco_find/src/core/theme/i_theme.dart';
import 'package:iveco_find/src/core/theme/spaccing.dart';
import 'package:iveco_find/src/modules/home/pages/inventory/components/inventory_card_component.dart';
import 'package:iveco_find/src/modules/home/pages/inventory/controllers/inventories_controller.dart';
import 'package:iveco_find/src/shared/components/i_pagination.dart';
import 'package:iveco_find/src/shared/components/i_view.dart';
import 'package:iveco_find/src/shared/enums/inventory_status.dart';
import 'package:iveco_find/src/shared/utils/behaviour_page.dart';
import 'package:iveco_find/src/shared/utils/messegers/snackbar_util.dart';

/// Lista de Inventários (página do PageView da Home, só com `inventario:executar`).
class InventoriesPage extends StatefulWidget {
  /// Opcional (testes); por padrão vem do GetIt.
  final InventoriesController? controller;

  /// Abre a tela do Inventário; por padrão navega pela rota `inventory-details`.
  final Future<void> Function(BuildContext context, String id)? onOpenDetails;

  const InventoriesPage({super.key, this.controller, this.onOpenDetails});

  @override
  State<InventoriesPage> createState() => _InventoriesPageState();
}

class _InventoriesPageState extends State<InventoriesPage> {
  late final InventoriesController controller =
      widget.controller ?? GetIt.instance.get<InventoriesController>();

  @override
  void initState() {
    super.initState();
    controller.init();
  }

  Future<void> _openDetails(String id) async {
    final open = widget.onOpenDetails;
    if (open != null) {
      await open(context, id);
    } else {
      await context.pushNamed('inventory-details', extra: id);
    }
    if (mounted) controller.load();
  }

  Future<void> _openInventory() async {
    final l = AppLocalizations.of(context)!;
    String? selected;
    final locationId = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(l.inventoryOpen),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: md,
              children: [
                Text(l.inventoryOpenMessage),
                DropdownButtonFormField<String>(
                  key: const ValueKey('inventory-open-location'),
                  initialValue: selected,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: l.inventoryLocation),
                  items: [
                    for (final loc in controller.locations)
                      DropdownMenuItem(value: loc.id, child: Text(loc.nome)),
                  ],
                  onChanged: (v) => setDialogState(() => selected = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l.commonCancel),
            ),
            TextButton(
              onPressed: selected == null
                  ? null
                  : () => Navigator.of(context).pop(selected),
              child: Text(l.inventoryOpen),
            ),
          ],
        ),
      ),
    );
    if (locationId == null || !mounted) return;
    final result = await controller.open(locationId);
    if (!mounted) return;
    if (result.error != null) {
      SnackbarUtil.showError(context, message: result.error!);
      return;
    }
    SnackbarUtil.showSuccess(context, message: l.inventoryOpenSuccess);
    await _openDetails(result.inventory!.id);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final l = AppLocalizations.of(context)!;
        // O IView só assume a tela no erro: no loading os filtros continuam montados.
        return IView(
          behaviourPage: controller.behaviourPage == Behaviour.error
              ? Behaviour.error
              : Behaviour.success,
          onRetry: controller.load,
          floatingActionButton: FloatingActionButton.extended(
            onPressed: controller.opening ? null : _openInventory,
            icon: const Icon(Icons.add),
            label: Text(l.inventoryOpen),
          ),
          bottom: controller.pagination != null
              ? IPagination(
                  currentPage: controller.currentPage,
                  totalPage: controller.pagination!.calculateTotalPages,
                  onTapPage: controller.setCurrentPage,
                )
              : const SizedBox.shrink(),
          child: Padding(
            padding: EdgeInsets.all(md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: md,
              children: [
                Text(l.inventoriesTitle, style: ITheme.styles.titleBold()),
                Wrap(
                  spacing: md,
                  runSpacing: sm,
                  children: [
                    SizedBox(
                      width: 280,
                      child: DropdownButtonFormField<String?>(
                        key: const ValueKey('inventory-filter-location'),
                        initialValue: controller.locationId,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: l.inventoryLocation,
                        ),
                        items: [
                          DropdownMenuItem<String?>(
                            value: null,
                            child: Text(l.inventoryAllLocations),
                          ),
                          for (final loc in controller.locations)
                            DropdownMenuItem<String?>(
                              value: loc.id,
                              child: Text(loc.nome),
                            ),
                        ],
                        onChanged: controller.setLocation,
                      ),
                    ),
                    SizedBox(
                      width: 220,
                      child: DropdownButtonFormField<InventoryStatus?>(
                        key: const ValueKey('inventory-filter-status'),
                        initialValue: controller.status,
                        isExpanded: true,
                        decoration: InputDecoration(labelText: l.commonStatus),
                        items: [
                          DropdownMenuItem<InventoryStatus?>(
                            value: null,
                            child: Text(l.inventoryAllStatus),
                          ),
                          for (final s in InventoryStatus.values)
                            DropdownMenuItem<InventoryStatus?>(
                              value: s,
                              child: Text(s.label(l)),
                            ),
                        ],
                        onChanged: controller.setStatus,
                      ),
                    ),
                  ],
                ),
                Expanded(
                  child: controller.behaviourPage == Behaviour.loading
                      ? const Center(child: CircularProgressIndicator())
                      : controller.inventories.isEmpty
                      ? Center(child: Text(l.inventoriesEmpty))
                      : ListView.builder(
                          itemCount: controller.inventories.length,
                          itemBuilder: (context, index) {
                            final item = controller.inventories[index];
                            return InventoryCardComponent(
                              item: item,
                              onTap: () => _openDetails(item.id),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
