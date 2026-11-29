import 'package:flutter/material.dart';
import 'package:iveco_find/l10n/app_localizations.dart';
import 'package:iveco_find/src/core/theme/i_theme.dart';
import 'package:iveco_find/src/shared/models/active_model.dart';
import 'package:iveco_find/src/shared/models/active_summary_model.dart';

/// Item de Kit: um aviso de pertencimento por Kit, com atalho para a ficha do
/// Kit. `inUse` marca o Kit que está com a posse do item agora.
class KitMembershipCard extends StatelessWidget {
  final KitRefModel kit;
  final bool inUse;
  final VoidCallback onOpen;

  const KitMembershipCard({
    super.key,
    required this.kit,
    required this.inUse,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Card(
      color: ITheme.colors.primary.withValues(alpha: 0.08),
      child: ListTile(
        leading: Icon(Icons.inventory_2, color: ITheme.colors.primary),
        title: Text(
          l.kitBelongsTo(kit.codigoInterno, kit.nome),
          style: ITheme.styles.bodyBold(),
        ),
        subtitle: Text(
          inUse
              ? '${l.kitItemInUseBy(kit.codigoInterno)}. ${l.kitBelongsToHint}'
              : l.kitBelongsToHint,
        ),
        trailing: TextButton.icon(
          onPressed: onOpen,
          icon: Icon(Icons.open_in_new),
          label: Text(l.kitOpen),
        ),
      ),
    );
  }
}

/// Os cards de pertencimento do Ativo: um por Kit de `kits`, marcando o Kit
/// que está com a posse.
List<({KitRefModel kit, bool inUse})> kitMemberships(ActiveModel active) => [
  for (final kit in active.kits)
    (kit: kit, inUse: active.kitPosse?.id == kit.id),
];

/// Por que o item não acompanha o Kit: em uso por outro Kit (tem prioridade)
/// ou em Status diferente; `null` quando acompanha.
String? kitItemWarning(
  AppLocalizations l,
  ActiveModel kit,
  ActiveSummaryModel item,
) {
  if (kit.isHeldByOtherKit(item)) {
    return l.kitItemInUseBy(item.kitPosse!.codigoInterno);
  }
  if (item.status != kit.status) return l.kitItemDifferentStatus;
  return null;
}
