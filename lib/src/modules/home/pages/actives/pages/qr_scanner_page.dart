import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iveco_find/l10n/app_localizations.dart';
import 'package:iveco_find/src/core/theme/spaccing.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Leitor de QR Code da etiqueta do Ativo.
///
/// Fecha na primeira leitura com texto, devolvendo esse texto no `pop`.
/// Fechar sem ler devolve `null`.
class QrScannerPage extends StatefulWidget {
  const QrScannerPage({super.key});

  @override
  State<QrScannerPage> createState() => _QrScannerPageState();
}

class _QrScannerPageState extends State<QrScannerPage>
    with WidgetsBindingObserver {
  final _controller = MobileScannerController();

  /// Guarda contra leitura dupla: a câmera entrega o mesmo QR várias vezes
  /// antes do `pop` terminar, e só o primeiro pode sair da tela.
  bool _done = false;

  static const _frameSize = 240.0;

  void _onDetect(BarcodeCapture capture) {
    if (_done || !mounted) return;
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue?.trim();
      if (value == null || value.isEmpty) continue;
      _done = true;
      _controller.stop();
      context.pop(value);
      return;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  /// Com controller externo o `MobileScanner` não observa o ciclo de vida:
  /// desliga a câmera em segundo plano e religa ao voltar (se ainda não leu).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
        _controller.stop();
      case AppLifecycleState.resumed:
        if (!_done) _controller.start();
      default:
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(l.qrScannerTitle),
        actions: [
          ValueListenableBuilder<MobileScannerState>(
            valueListenable: _controller,
            builder: (context, state, _) {
              if (!state.isInitialized ||
                  state.error != null ||
                  state.torchState == TorchState.unavailable) {
                return const SizedBox.shrink();
              }
              return IconButton(
                key: const Key('qr-scanner-torch'),
                tooltip: l.qrScannerTorch,
                icon: Icon(
                  state.torchState == TorchState.on
                      ? Icons.flash_on
                      : Icons.flash_off,
                ),
                onPressed: _controller.toggleTorch,
              );
            },
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          // Só lê o que está dentro da moldura (várias etiquetas na prateleira).
          final window = Rect.fromCenter(
            center: constraints.biggest.center(Offset.zero),
            width: _frameSize,
            height: _frameSize,
          );
          return MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            scanWindow: window,
            errorBuilder: (context, error) => QrScannerError(error: error),
            overlayBuilder: (context, _) =>
                _Frame(window: window, hint: l.qrScannerHint),
          );
        },
      ),
    );
  }
}

/// Moldura sobre a área de leitura ([window], a mesma do `scanWindow`) com a dica abaixo.
class _Frame extends StatelessWidget {
  final Rect window;
  final String hint;

  const _Frame({required this.window, required this.hint});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned.fromRect(
            rect: window,
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 3),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          Positioned(
            top: window.bottom + md,
            left: md,
            right: md,
            child: Text(
              hint,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

/// Câmera negada ou indisponível: mensagem na tela, o voltar da AppBar segue ativo.
/// Pública para teste.
class QrScannerError extends StatelessWidget {
  final MobileScannerException error;

  const QrScannerError({super.key, required this.error});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: sm,
            children: [
              const Icon(Icons.no_photography, color: Colors.white, size: 48),
              Text(
                denied ? l.qrScannerPermissionDenied : l.qrScannerUnavailable,
                key: const Key('qr-scanner-error'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 18),
              ),
              if (denied)
                Text(
                  l.qrScannerPermissionDeniedHint,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
