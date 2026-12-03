import 'dart:js_interop';
import 'dart:typed_data';

import 'package:iveco_find/src/modules/home/pages/actives/controllers/active_attachments_controller.dart';
import 'package:web/web.dart' as web;

import 'clipboard_attachment.dart';

/// Web: o conteúdo chega pelo evento `paste` do documento (sem pedir permissão).
const viaPasteEvent = true;

/// A leitura sob demanda pediria permissão ao navegador: na web só [listenPaste].
Future<ClipboardPasteResult> readClipboard() async =>
    const ClipboardPasteResult.empty();

/// Ouve o `paste` do documento. Os `File` são tirados do evento na hora (o
/// `clipboardData` deixa de ser legível depois); os bytes, só se o colar for
/// aceito pela aba.
void Function() listenPaste(
  void Function(Future<ClipboardPasteResult> Function() read) onPaste,
) {
  final listener = (web.Event event) {
    final files = <web.File>[];
    try {
      final list = (event as web.ClipboardEvent).clipboardData?.files;
      if (list != null) {
        for (var i = 0; i < list.length; i++) {
          final f = list.item(i);
          if (f != null) files.add(f);
        }
      }
    } catch (_) {}
    onPaste(() => _read(files));
  }.toJS;
  web.document.addEventListener('paste', listener);
  return () => web.document.removeEventListener('paste', listener);
}

Future<ClipboardPasteResult> _read(List<web.File> files) async {
  try {
    var accepted = false;
    for (final f in files) {
      final name = pastedFileName(f.name, f.type);
      if (name == null) continue;
      accepted = true;
      final buffer = await f.arrayBuffer().toDart;
      final bytes = Uint8List.view(buffer.toDart);
      if (bytes.isEmpty) continue;
      return ClipboardPasteResult.file(
        PickedAttachmentFile(bytes: bytes, name: name),
      );
    }
    // Sem arquivo, ou só arquivos aceitos vazios: nada para colar.
    return files.isEmpty || accepted
        ? const ClipboardPasteResult.empty()
        : const ClipboardPasteResult.unsupported();
  } catch (_) {
    return const ClipboardPasteResult.empty();
  }
}
