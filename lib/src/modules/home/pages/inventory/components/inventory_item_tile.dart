import 'package:flutter/material.dart';
import 'package:iveco_find/l10n/app_localizations.dart';
import 'package:iveco_find/src/core/theme/i_theme.dart';
import 'package:iveco_find/src/modules/home/pages/inventory/components/inventory_status_tag.dart';
import 'package:iveco_find/src/shared/enums/inventory_status.dart';
import 'package:iveco_find/src/shared/models/inventory_item_model.dart';
import 'package:iveco_find/src/shared/utils/helpers/date_helper.dart';

/// Linha de um item do Inventário. `onToggle == null` = somente leitura.
class InventoryItemTile extends StatelessWidget {
  final InventoryItemModel item;
  final VoidCallback? onToggle;
  final bool busy;
  const InventoryItemTile({
    super.key,
    required this.item,
    required this.onToggle,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final details = [
      item.codigoInterno,
      if (item.patrimonio != null) l.inventoryPatrimony(item.patrimonio!),
      if (item.ehKit) l.inventoryIsKit,
      if (item.kit != null) l.inventoryKitOf(item.kit!.codigoInterno),
    ].join(' · ');
    final found = item.encontradoPor != null && item.encontradoEm != null
        ? l.inventoryFoundBy(
            item.encontradoPor!.nome,
            DateHelper.formatDateTime(item.encontradoEm!),
          )
        : l.inventoryNotMarked;
    final divergence = item.divergencia;
    return ListTile(
      key: ValueKey('inventory-item-${item.ativoId}'),
      leading: busy
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Checkbox(
              value: item.isFound,
              onChanged: onToggle == null ? null : (_) => onToggle!(),
            ),
      title: Text(item.nome, style: ITheme.styles.bodyBold()),
      subtitle: Text('$details\n$found'),
      isThreeLine: true,
      trailing: divergence != null
          ? InventoryTag(
              label: divergence.label(l),
              color: divergenceColor(
                divergence == InventoryDivergence.foraDoLugar,
              ),
            )
          : item.foraDoLugar
          ? InventoryTag(
              label: l.inventoryDivergenceOutOfPlace,
              color: divergenceColor(true),
            )
          : null,
      onTap: onToggle == null || busy ? null : onToggle,
    );
  }
}
