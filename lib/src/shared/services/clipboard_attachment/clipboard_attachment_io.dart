import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:iveco_find/src/modules/home/pages/actives/controllers/active_attachments_controller.dart';
import 'package:pasteboard/pasteboard.dart';

import 'clipboard_attachment.dart';

/// Desktop: lê sob demanda no atalho de teclado.
const viaPasteEvent = false;

/// Primeiro arquivo copiado (Finder/Explorer) com extensão aceita e conteúdo;
/// senão a imagem copiada (captura de tela). Nunca lança.
Future<ClipboardPasteResult> readClipboard() async {
  try {
    // No macOS uma imagem copiada do navegador também traz a URL (http), cujo
    // `path` não é um arquivo local: só contam os arquivos que existem.
    final files = (await Pasteboard.files())
        .where((path) => path.isNotEmpty && File(path).existsSync())
        .toList();
    var rejected = false;
    for (final path in files) {
      final name = path.split(Platform.pathSeparator).last;
      if (!clipboardAccepts(name)) {
        rejected = true;
        continue;
      }
      final bytes = await File(path).readAsBytes();
      if (bytes.isEmpty) continue;
      return ClipboardPasteResult.file(
        PickedAttachmentFile(bytes: bytes, name: name),
      );
    }
    final image = await Pasteboard.image;
    if (image != null && image.isNotEmpty) {
      // BMP → PNG (Windows) fora da thread da UI.
      return await compute(clipboardImageResult, image);
    }
    return rejected
        ? const ClipboardPasteResult.unsupported()
        : const ClipboardPasteResult.empty();
  } catch (_) {
    return const ClipboardPasteResult.empty();
  }
}

/// Sem evento `paste` fora da web.
void Function() listenPaste(
  void Function(Future<ClipboardPasteResult> Function() read) onPaste,
) => () {};
