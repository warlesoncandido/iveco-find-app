import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:iveco_find/src/core/images.dart';
import 'package:iveco_find/src/core/pais/pais_controller.dart';

/// Bandeira do país pelo código. Sem a imagem (arquivo ausente ou código sem
/// bandeira), mostra o próprio código (`BR`, `AR`).
class PaisFlag extends StatelessWidget {
  final String codigo;
  final double height;
  final Color? fallbackColor;

  const PaisFlag({
    super.key,
    required this.codigo,
    this.height = 20,
    this.fallbackColor,
  });

  @override
  Widget build(BuildContext context) {
    final fallback = Text(
      codigo,
      key: ValueKey('pais-flag-fallback-$codigo'),
      style: TextStyle(fontWeight: FontWeight.bold, color: fallbackColor),
    );
    final asset = IvecoImages.flag(codigo);
    if (asset == null) return fallback;
    return Image.asset(
      asset,
      height: height,
      semanticLabel: codigo,
      errorBuilder: (context, error, stackTrace) => fallback,
    );
  }
}

/// Bandeira e nome do país da sessão (topo da Home). Vazio sem país escolhido.
class PaisBadge extends StatelessWidget {
  /// Opcional (testes); por padrão vem do GetIt, se registrado.
  final PaisController? controller;
  final Color? color;

  const PaisBadge({super.key, this.controller, this.color});

  @override
  Widget build(BuildContext context) {
    final paisController =
        controller ??
        (GetIt.instance.isRegistered<PaisController>()
            ? GetIt.instance.get<PaisController>()
            : null);
    if (paisController == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: paisController,
      builder: (context, _) {
        final pais = paisController.current;
        if (pais == null) return const SizedBox.shrink();
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PaisFlag(codigo: pais.codigo, fallbackColor: color),
            const SizedBox(width: 8),
            Text(pais.nome, style: TextStyle(color: color)),
          ],
        );
      },
    );
  }
}
