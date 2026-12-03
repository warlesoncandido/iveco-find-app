import 'package:flutter/material.dart';
import 'package:iveco_find/src/core/theme/i_theme.dart';

/// Etiqueta colorida (status do Inventário ou Divergência).
class InventoryTag extends StatelessWidget {
  final String label;
  final Color color;
  const InventoryTag({super.key, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(label, style: ITheme.styles.bodyTinyBold(color: color)),
    );
  }
}

/// Cor de cada Divergência na tela.
Color divergenceColor(bool outOfPlace) =>
    outOfPlace ? Colors.orange : Colors.red;
