import 'package:flutter/material.dart';
import 'package:iveco_find/l10n/app_localizations.dart';
import 'package:iveco_find/src/core/theme/i_theme.dart';
import 'package:iveco_find/src/core/theme/spaccing.dart';
import 'package:iveco_find/src/modules/home/pages/inventory/components/inventory_status_tag.dart';
import 'package:iveco_find/src/shared/enums/inventory_status.dart';
import 'package:iveco_find/src/shared/models/inventory_summary_model.dart';
import 'package:iveco_find/src/shared/utils/helpers/date_helper.dart';

/// Card de um Inventário na lista.
class InventoryCardComponent extends StatelessWidget {
  final InventorySummaryModel item;
  final VoidCallback onTap;
  const InventoryCardComponent({
    super.key,
    required this.item,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Card(
      color: ITheme.colors.branco,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: xs,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l.inventoryTitleOf(
                        DateHelper.formatDateTime(item.abertoEm),
                      ),
                      style: ITheme.styles.bodyBold(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  InventoryTag(
                    label: item.status.label(l),
                    color: item.status.color,
                  ),
                ],
              ),
              Text(
                l.inventoryOpenedBy(
                  item.abertoPor.nome,
                  DateHelper.formatDateTime(item.abertoEm),
                ),
                style: ITheme.styles.bodySmallLight(),
              ),
              Text(
                '${l.inventoryProgress(item.conferidos, item.total)} · '
                '${l.inventoryOutOfPlaceCount(item.foraDoLugar)}',
                style: ITheme.styles.bodySmallRegular(),
              ),
              if (item.status == InventoryStatus.aberto)
                LinearProgressIndicator(value: item.progress),
            ],
          ),
        ),
      ),
    );
  }
}
