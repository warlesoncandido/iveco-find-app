import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:intl/intl.dart';
import 'package:iveco_find/src/modules/home/pages/actives/controllers/active_attachments_controller.dart';
import 'package:iveco_find/src/shared/models/attachment_model.dart';

import 'clipboard_attachment_io.dart'
    if (dart.library.js_interop) 'clipboard_attachment_web.dart'
    as impl;

/// O que veio da área de transferência ao colar.
enum ClipboardPasteStatus {
  /// [ClipboardPasteResult.file] pronto para o envio.
  file,

  /// Nada de arquivo ou imagem (vazia, só texto ou falha ao ler).
  empty,

  /// Arquivo ou imagem fora de [AttachmentModel.allowedExtensions].
  unsupported,
}

class ClipboardPasteResult {
  final ClipboardPasteStatus status;
  final PickedAttachmentFile? file;

  const ClipboardPasteResult._(this.status, [this.file]);

  const ClipboardPasteResult.empty() : this._(ClipboardPasteStatus.empty);
  const ClipboardPasteResult.unsupported()
    : this._(ClipboardPasteStatus.unsupported);
  ClipboardPasteResult.file(PickedAttachmentFile file)
    : this._(ClipboardPasteStatus.file, file);
}

/// Lê um Anexo (imagem ou PDF/imagem copiado) da área de transferência.
///
/// Desktop: [read] sob demanda, no atalho Ctrl+V/⌘V (via `pasteboard`).
/// Web: o conteúdo chega pelo evento `paste` do documento ([listen]); a API
/// assíncrona do navegador pede permissão (e não existe no Firefox).
/// Nunca lança: falha ao ler vira [ClipboardPasteStatus.empty].
abstract class ClipboardAttachmentReader {
  /// `true` quando o conteúdo chega por [listen] e não pelo atalho de teclado.
  bool get viaPasteEvent;

  /// Lê a área de transferência agora (desktop): primeiro arquivo aceito, senão
  /// a imagem copiada.
  Future<ClipboardPasteResult> read();

  /// Assina o evento `paste` (web). [onPaste] recebe uma leitura preguiçosa:
  /// quem ignora o colar não paga a leitura. Devolve a função que cancela.
  void Function() listen(
    void Function(Future<ClipboardPasteResult> Function() read) onPaste,
  );
}

class PlatformClipboardAttachmentReader implements ClipboardAttachmentReader {
  const PlatformClipboardAttachmentReader();

  @override
  bool get viaPasteEvent => impl.viaPasteEvent;

  @override
  Future<ClipboardPasteResult> read() => impl.readClipboard();

  @override
  void Function() listen(
    void Function(Future<ClipboardPasteResult> Function() read) onPaste,
  ) => impl.listenPaste(onPaste);
}

/// Extensão (minúscula, sem ponto) do nome; `''` sem extensão.
String clipboardExtensionOf(String name) {
  final dot = name.lastIndexOf('.');
  return dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
}

bool clipboardAccepts(String name) =>
    AttachmentModel.allowedExtensions.contains(clipboardExtensionOf(name));

/// Nome dado à imagem colada sem nome: `imagem_yyyyMMdd_HHmmss.<ext>`.
String pastedImageName(String extension, [DateTime? now]) =>
    'imagem_${DateFormat('yyyyMMdd_HHmmss').format(now ?? DateTime.now())}.$extension';

/// Nome para o envio de um arquivo colado no navegador ([name] e [mimeType] do
/// `File`); `null` quando o formato não é aceito. A imagem colada (captura de
/// tela) chega com o nome genérico `image.png` ou sem nome: recebe
/// `imagem_<data>.<ext>`. Sem extensão, ela vem do MIME.
String? pastedFileName(String name, String mimeType, [DateTime? now]) {
  final trimmed = name.trim();
  final mime = mimeType.toLowerCase();
  final byMime = switch (mime) {
    'application/pdf' => 'pdf',
    'image/jpeg' => 'jpg',
    'image/png' => 'png',
    'image/webp' => 'webp',
    _ => null,
  };
  final generic = trimmed.isEmpty || RegExp(r'^image\.\w+$').hasMatch(trimmed);
  if (generic && mime.startsWith('image/')) {
    return byMime == null ? null : pastedImageName(byMime, now);
  }
  if (trimmed.isNotEmpty && clipboardAccepts(trimmed)) return trimmed;
  if (trimmed.isEmpty || clipboardExtensionOf(trimmed).isEmpty) {
    if (byMime == null) return null;
    return trimmed.isEmpty ? 'arquivo.$byMime' : '$trimmed.$byMime';
  }
  return null;
}

/// Imagem sem nome (bytes crus do sistema): nomeia pela assinatura dos bytes.
/// BMP (o que o Windows entrega) é convertido para PNG; outros formatos são
/// recusados.
ClipboardPasteResult clipboardImageResult(Uint8List bytes, [DateTime? now]) {
  if (bytes.isEmpty) return const ClipboardPasteResult.empty();
  var data = bytes;
  var ext = _extensionBySignature(data);
  if (ext == 'bmp') {
    final decoded = img.decodeBmp(data);
    if (decoded == null) return const ClipboardPasteResult.unsupported();
    data = img.encodePng(decoded);
    ext = 'png';
  }
  if (ext == null) return const ClipboardPasteResult.unsupported();
  return ClipboardPasteResult.file(
    PickedAttachmentFile(bytes: data, name: pastedImageName(ext, now)),
  );
}

String? _extensionBySignature(Uint8List b) {
  bool starts(List<int> sig, [int offset = 0]) {
    if (b.length < offset + sig.length) return false;
    for (var i = 0; i < sig.length; i++) {
      if (b[offset + i] != sig[i]) return false;
    }
    return true;
  }

  if (starts([0x89, 0x50, 0x4E, 0x47])) return 'png';
  if (starts([0xFF, 0xD8, 0xFF])) return 'jpg';
  if (starts([0x52, 0x49, 0x46, 0x46]) && starts([0x57, 0x45, 0x42, 0x50], 8)) {
    return 'webp';
  }
  if (starts([0x42, 0x4D])) return 'bmp';
  return null;
}
