import 'package:flutter/material.dart';
import 'package:iveco_find/l10n/app_localizations.dart';
import 'package:iveco_find/src/core/theme/i_theme.dart';
import 'package:iveco_find/src/modules/home/pages/inventory/components/inventory_status_tag.dart';
import 'package:iveco_find/src/shared/enums/inventory_status.dart';
import 'package:iveco_find/src/shared/models/inventory_item_model.dart';
import 'package:iveco_find/src/shared/utils/helpers/date_helper.dart';

/// Linha de um item do Inventário. O Setor esperado está no título do grupo;
/// marcado em outro Setor, a linha mostra onde foi encontrado.
/// `onToggle == null` = somente leitura.
class InventoryItemTile extends StatelessWidget {
  final InventoryItemModel item;

  /// Toque/checkbox: marca no Setor esperado ou desmarca.
  final VoidCallback? onToggle;

  /// "Encontrado em outro Setor"; `null` = sem a ação.
  final VoidCallback? onFoundElsewhere;
  final bool busy;

  const InventoryItemTile({
    super.key,
    required this.item,
    required this.onToggle,
    this.onFoundElsewhere,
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
    final foundAt = item.isOutOfPlace && item.setorEncontrado != null
        ? l.inventoryFoundAt(
            '${item.localidadeEncontrada?.nome ?? ''} / ${item.setorEncontrado!.nome}',
          )
        : null;
    final lines = [details, found, ?foundAt];
    final tag = switch (item.situacao) {
      InventoryItemSituation.foraDoLugar => InventoryTag(
        label: item.situacao.label(l),
        color: divergenceColor(true),
      ),
      InventoryItemSituation.naoEncontrado => InventoryTag(
        label: item.situacao.label(l),
        color: divergenceColor(false),
      ),
      _ => null,
    };
    final elsewhere = onFoundElsewhere;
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
      subtitle: Text(lines.join('\n')),
      isThreeLine: true,
      trailing: tag == null && elsewhere == null
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ?tag,
                if (elsewhere != null)
                  IconButton(
                    key: ValueKey('inventory-elsewhere-${item.ativoId}'),
                    tooltip: l.inventoryFoundElsewhere,
                    onPressed: busy ? null : elsewhere,
                    icon: const Icon(Icons.wrong_location_outlined),
                  ),
              ],
            ),
      onTap: onToggle == null || busy ? null : onToggle,
    );
  }
}
