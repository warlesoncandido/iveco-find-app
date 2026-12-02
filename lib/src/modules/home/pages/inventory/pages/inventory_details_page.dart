import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:iveco_find/l10n/app_localizations.dart';
import 'package:iveco_find/src/core/theme/i_theme.dart';
import 'package:iveco_find/src/core/theme/spaccing.dart';
import 'package:iveco_find/src/modules/home/controllers/home_controller.dart';
import 'package:iveco_find/src/modules/home/pages/inventory/components/inventory_add_out_of_place_dialog.dart';
import 'package:iveco_find/src/modules/home/pages/inventory/components/inventory_item_tile.dart';
import 'package:iveco_find/src/modules/home/pages/inventory/components/inventory_status_tag.dart';
import 'package:iveco_find/src/modules/home/pages/inventory/controllers/inventory_details_controller.dart';
import 'package:iveco_find/src/shared/components/i_view.dart';
import 'package:iveco_find/src/shared/enums/inventory_status.dart';
import 'package:iveco_find/src/shared/enums/permission.dart';
import 'package:iveco_find/src/shared/models/inventory_item_model.dart';
import 'package:iveco_find/src/shared/models/inventory_summary_model.dart';
import 'package:iveco_find/src/shared/utils/helpers/date_helper.dart';
import 'package:iveco_find/src/shared/utils/messegers/snackbar_util.dart';

/// Tela do Inventário: conferência (aberto) ou resultado somente leitura
/// (encerrado com as Divergências; cancelado sem Divergências).
class InventoryDetailsPage extends StatefulWidget {
  final String inventoryId;

  /// Opcional (testes); por padrão vem do GetIt.
  final InventoryDetailsController? controller;

  /// Encerrar/cancelar (`inventario:encerrar`); por padrão vem do Perfil logado.
  final bool? canClose;

  const InventoryDetailsPage({
    super.key,
    required this.inventoryId,
    this.controller,
    this.canClose,
  });

  @override
  State<InventoryDetailsPage> createState() => _InventoryDetailsPageState();
}

class _InventoryDetailsPageState extends State<InventoryDetailsPage> {
  late final InventoryDetailsController controller =
      widget.controller ?? GetIt.instance.get<InventoryDetailsController>();

  late final bool _canClose =
      widget.canClose ??
      GetIt.instance.get<HomeController>().can(Permission.inventarioEncerrar);

  final _filter = TextEditingController();

  @override
  void initState() {
    super.initState();
    controller.load(widget.inventoryId);
  }

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  void _showError(String? message) {
    if (message != null && mounted) {
      SnackbarUtil.showError(context, message: message);
    }
  }

  Future<void> _refresh() async => _showError(await controller.refresh());

  Future<void> _toggle(InventoryItemModel item) async =>
      _showError(await controller.toggle(item));

  Future<void> _addOutOfPlace() async {
    final active = await showInventoryAddOutOfPlaceDialog(
      context,
      search: controller.searchActives,
    );
    if (active == null || !mounted) return;
    _showError(await controller.addOutOfPlace(active.id));
  }

  Future<bool> _confirm(String title, String message, String action) async {
    final l = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.inventoryBack),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              action,
              style: TextStyle(color: ITheme.colors.alizarin),
            ),
          ),
        ],
      ),
    );
    return confirmed == true && mounted;
  }

  Future<void> _close() async {
    final l = AppLocalizations.of(context)!;
    // Contagens atualizadas antes de confirmar: outro Usuário pode ter marcado.
    // Sem elas, não confirma com números velhos.
    final refreshError = await controller.refresh();
    if (refreshError != null) return _showError(refreshError);
    final inv = controller.inventory;
    if (inv == null || !inv.isOpen || !mounted) return;
    final ok = await _confirm(
      l.inventoryCloseTitle,
      l.inventoryCloseMessage(
        inv.esperados,
        inv.marcados,
        inv.pendentes,
        inv.foraDoLugar,
      ),
      l.inventoryClose,
    );
    if (!ok) return;
    final error = await controller.close();
    if (!mounted) return;
    if (error != null) return _showError(error);
    SnackbarUtil.showSuccess(context, message: l.inventoryCloseSuccess);
  }

  Future<void> _cancel() async {
    final l = AppLocalizations.of(context)!;
    final ok = await _confirm(
      l.inventoryCancel,
      l.inventoryCancelMessage,
      l.inventoryCancel,
    );
    if (!ok) return;
    final error = await controller.cancel();
    if (!mounted) return;
    if (error != null) return _showError(error);
    SnackbarUtil.showSuccess(context, message: l.inventoryCancelSuccess);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final inv = controller.inventory;
        return Scaffold(
          appBar: AppBar(
            title: Text(inv?.localidade.nome ?? l.inventoriesTitle),
            actions: [
              IconButton(
                key: const ValueKey('inventory-refresh'),
                tooltip: l.inventoryRefresh,
                onPressed: controller.refreshing ? null : _refresh,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          body: IView(
            behaviourPage: controller.behaviourPage,
            onRetry: () => controller.load(widget.inventoryId),
            bottom: const SizedBox.shrink(),
            floatingActionButton: const SizedBox.shrink(),
            child: inv == null ? const SizedBox.shrink() : _content(inv, l),
          ),
        );
      },
    );
  }

  Widget _content(InventorySummaryModel inv, AppLocalizations l) {
    final entries = <Widget>[
      _header(inv, l),
      if (inv.isOpen) ..._openActions(l),
      ...switch (inv.status) {
        InventoryStatus.encerrado => _divergences(l),
        InventoryStatus.cancelado => [
          Padding(
            padding: EdgeInsets.symmetric(vertical: sm),
            child: Text(
              l.inventoryCanceledNote,
              style: ITheme.styles.bodySmallLight(),
            ),
          ),
          ..._groupedItems(l, readOnly: true),
        ],
        InventoryStatus.aberto => _groupedItems(l, readOnly: false),
      },
    ];
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView.builder(
        padding: EdgeInsets.all(md),
        itemCount: entries.length,
        itemBuilder: (context, index) => entries[index],
      ),
    );
  }

  Widget _header(InventorySummaryModel inv, AppLocalizations l) {
    final closedBy = inv.encerradoPor;
    final closedAt = inv.encerradoEm;
    return Card(
      color: ITheme.colors.branco,
      child: Padding(
        padding: EdgeInsets.all(md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: sm,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    inv.localidade.nome,
                    style: ITheme.styles.subTitleBold(),
                  ),
                ),
                InventoryTag(
                  label: inv.status.label(l),
                  color: inv.status.color,
                ),
              ],
            ),
            Text(
              l.inventoryOpenedBy(
                inv.abertoPor.nome,
                DateHelper.formatDateTime(inv.abertoEm),
              ),
              style: ITheme.styles.bodySmallLight(),
            ),
            if (closedBy != null && closedAt != null)
              Text(
                (inv.status == InventoryStatus.cancelado
                    ? l.inventoryCanceledBy
                    : l.inventoryClosedBy)(
                  closedBy.nome,
                  DateHelper.formatDateTime(closedAt),
                ),
                style: ITheme.styles.bodySmallLight(),
              ),
            Wrap(
              spacing: _lg,
              runSpacing: sm,
              children: [
                _stat(l.inventorySummaryExpected, inv.esperados),
                _stat(l.inventorySummaryFound, inv.marcados),
                if (inv.status != InventoryStatus.cancelado)
                  _stat(l.inventorySummaryNotFound, inv.pendentes),
                _stat(l.inventorySummaryOutOfPlace, inv.foraDoLugar),
              ],
            ),
            if (inv.isOpen) ...[
              LinearProgressIndicator(value: inv.progress),
              Text(l.inventoryProgress(inv.marcados, inv.esperados)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _stat(String label, int value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: ITheme.styles.bodyTinyRegular()),
        Text('$value', style: ITheme.styles.headerBold()),
      ],
    );
  }

  List<Widget> _openActions(AppLocalizations l) {
    return [
      SizedBox(height: md),
      Wrap(
        spacing: sm,
        runSpacing: sm,
        children: [
          OutlinedButton.icon(
            onPressed: _addOutOfPlace,
            icon: const Icon(Icons.add_location_alt_outlined),
            label: Text(l.inventoryAddOutOfPlace),
          ),
          if (_canClose) ...[
            FilledButton.icon(
              onPressed: controller.actionLoading ? null : _close,
              icon: const Icon(Icons.task_alt),
              label: Text(l.inventoryClose),
            ),
            TextButton(
              onPressed: controller.actionLoading ? null : _cancel,
              child: Text(
                l.inventoryCancel,
                style: TextStyle(color: ITheme.colors.alizarin),
              ),
            ),
          ],
        ],
      ),
      SizedBox(height: md),
      TextField(
        key: const ValueKey('inventory-filter'),
        controller: _filter,
        onChanged: controller.setQuery,
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          labelText: l.inventoryFilter,
        ),
      ),
    ];
  }

  List<Widget> _groupedItems(AppLocalizations l, {required bool readOnly}) {
    final groups = controller.itemsBySection;
    if (groups.isEmpty) {
      return [
        Padding(
          padding: EdgeInsets.all(_lg),
          child: Center(child: Text(l.inventoryItemsEmpty)),
        ),
      ];
    }
    return [
      for (final entry in groups.entries) ...[
        Padding(
          padding: EdgeInsets.only(top: md, bottom: xs),
          child: Text(
            '${entry.value.name} (${entry.value.items.where((i) => i.isFound).length}/${entry.value.items.length})',
            style: ITheme.styles.bodyBold(color: ITheme.colors.primary),
          ),
        ),
        for (final item in entry.value.items)
          InventoryItemTile(
            item: item,
            busy: controller.busy.contains(item.ativoId),
            onToggle: readOnly ? null : () => _toggle(item),
          ),
      ],
    ];
  }

  List<Widget> _divergences(AppLocalizations l) {
    final list = controller.divergences;
    return [
      Padding(
        padding: EdgeInsets.only(top: md, bottom: xs),
        child: Text(
          l.inventoryDivergencesTitle,
          style: ITheme.styles.subTitleBold(),
        ),
      ),
      if (list.isEmpty)
        Padding(
          padding: EdgeInsets.all(md),
          child: Text(l.inventoryNoDivergences),
        )
      else
        for (final item in list) InventoryItemTile(item: item, onToggle: null),
    ];
  }
}

/// Espaçamento maior que `md` para separar blocos.
const double _lg = 24;
