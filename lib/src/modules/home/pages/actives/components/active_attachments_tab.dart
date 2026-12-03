import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:iveco_find/l10n/app_localizations.dart';
import 'package:iveco_find/src/core/theme/i_theme.dart';
import 'package:iveco_find/src/core/theme/spaccing.dart';
import 'package:iveco_find/src/modules/home/pages/actives/controllers/active_attachments_controller.dart';
import 'package:iveco_find/src/shared/models/attachment_model.dart';
import 'package:iveco_find/src/shared/pages/error_page.dart';
import 'package:iveco_find/src/shared/services/clipboard_attachment/clipboard_attachment.dart';
import 'package:iveco_find/src/shared/utils/behaviour_page.dart';
import 'package:iveco_find/src/shared/utils/helpers/date_helper.dart';
import 'package:iveco_find/src/shared/utils/helpers/platform_helper.dart';
import 'package:iveco_find/src/shared/utils/messegers/snackbar_util.dart';

/// Aba "Arquivos" da ficha do Ativo. Enviar, renomear e remover só com [canEdit]
/// (`ativos:escrever` e Ativo não Baixado); listar e abrir valem para todos.
///
/// No desktop e na web, com [canEdit], Ctrl+V (⌘V no macOS) anexa a imagem
/// copiada (captura) ou o arquivo PDF/imagem copiado, pelo mesmo fluxo do botão
/// (categoria → envio).
class ActiveAttachmentsTab extends StatefulWidget {
  final ActiveAttachmentsController controller;
  final bool canEdit;

  /// Abre o visualizador com o conteúdo carregado. Padrão: rota
  /// `attachment-viewer` (testes trocam para não depender do GoRouter).
  final void Function(
    BuildContext context,
    AttachmentModel attachment,
    Uint8List bytes,
  )?
  openViewer;

  /// Leitor da área de transferência. Padrão: o da plataforma no desktop/web;
  /// no Android/iOS não há colar (testes injetam um falso).
  final ClipboardAttachmentReader? clipboardReader;

  const ActiveAttachmentsTab({
    super.key,
    required this.controller,
    required this.canEdit,
    this.openViewer,
    this.clipboardReader,
  });

  /// Câmera só no app Android/iOS (na web, o seletor de arquivos basta).
  static bool get cameraAvailable =>
      !PlatformHelper.isWeb && PlatformHelper.isMobile;

  /// Colar com o teclado: desktop e web num computador (no celular, app ou
  /// navegador, não há atalho).
  static bool get pasteAvailable =>
      PlatformHelper.isDesktop ||
      (PlatformHelper.isWeb && !PlatformHelper.isMobile);

  @override
  State<ActiveAttachmentsTab> createState() => _ActiveAttachmentsTabState();
}

class _ActiveAttachmentsTabState extends State<ActiveAttachmentsTab> {
  ActiveAttachmentsController get controller => widget.controller;
  bool get canEdit => widget.canEdit;

  ClipboardAttachmentReader? get _reader =>
      widget.clipboardReader ??
      (ActiveAttachmentsTab.pasteAvailable
          ? const PlatformClipboardAttachmentReader()
          : null);

  /// Cancela a escuta atual (atalho ou evento `paste`); `null` sem escuta.
  void Function()? _stopPaste;

  /// Lendo a área de transferência: um segundo Ctrl+V não abre outro diálogo.
  bool _pasting = false;

  @override
  void initState() {
    super.initState();
    _syncPaste();
  }

  @override
  void didUpdateWidget(covariant ActiveAttachmentsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.canEdit != widget.canEdit ||
        oldWidget.clipboardReader != widget.clipboardReader) {
      _stopPaste?.call();
      _stopPaste = null;
      _syncPaste();
    }
  }

  @override
  void dispose() {
    _stopPaste?.call();
    super.dispose();
  }

  /// Só escuta o colar com [canEdit] e um leitor (desktop/web).
  void _syncPaste() {
    final reader = _reader;
    if (!canEdit || reader == null) return;
    if (reader.viaPasteEvent) {
      _stopPaste = reader.listen(_handlePaste);
    } else {
      bool handler(KeyEvent event) => _onKey(event, reader);
      HardwareKeyboard.instance.addHandler(handler);
      _stopPaste = () => HardwareKeyboard.instance.removeHandler(handler);
    }
  }

  static bool get _isApple =>
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.iOS;

  bool _onKey(KeyEvent event, ClipboardAttachmentReader reader) {
    if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.keyV) {
      return false;
    }
    final keyboard = HardwareKeyboard.instance;
    final modifier = _isApple
        ? keyboard.isMetaPressed
        : keyboard.isControlPressed;
    if (!modifier || keyboard.isAltPressed || keyboard.isShiftPressed) {
      return false;
    }
    if (!_canPaste()) return false;
    _handlePaste(reader.read);
    return true;
  }

  /// Regras para ignorar o colar: sem permissão, aba sem lista, ocupado (enviando
  /// ou abrindo um Anexo), outra rota/diálogo por cima ou campo de texto com
  /// foco (o colar é dele).
  bool _canPaste() {
    if (!mounted || !canEdit || _pasting) return false;
    // Abrindo um Anexo: o visualizador iria por cima do diálogo de categoria.
    if (controller.behaviour != Behaviour.success ||
        controller.busy ||
        controller.openingId != null) {
      return false;
    }
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return false;
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused != null &&
        (focused.widget is EditableText ||
            focused.findAncestorWidgetOfExactType<EditableText>() != null)) {
      return false;
    }
    return true;
  }

  Future<void> _handlePaste(
    Future<ClipboardPasteResult> Function() read,
  ) async {
    if (!_canPaste()) return;
    _pasting = true;
    final ClipboardPasteResult result;
    try {
      result = await read();
    } finally {
      _pasting = false;
    }
    if (!mounted) return;
    final l = AppLocalizations.of(context)!;
    switch (result.status) {
      case ClipboardPasteStatus.empty:
        SnackbarUtil.showError(context, message: l.attachmentPasteEmpty);
      case ClipboardPasteStatus.unsupported:
        SnackbarUtil.showError(context, message: l.attachmentPasteUnsupported);
      case ClipboardPasteStatus.file:
        // O estado pode ter mudado durante a leitura.
        if (!_canPaste()) return;
        await _send(context, result.file!);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final l = AppLocalizations.of(context)!;
        // Scaffold interno só para o FAB ficar fixo sobre a aba "Arquivos".
        return Scaffold(
          backgroundColor: Colors.transparent,
          floatingActionButton:
              canEdit && controller.behaviour == Behaviour.success
              ? FloatingActionButton.extended(
                  key: const Key('attachment-add'),
                  heroTag: 'attachment-add',
                  backgroundColor: controller.busy
                      ? ITheme.colors.cinza145
                      : ITheme.colors.primary,
                  foregroundColor: ITheme.colors.branco,
                  onPressed: controller.busy ? null : () => _add(context),
                  icon: const Icon(Icons.upload_file),
                  label: Text(l.attachmentAdd),
                )
              : null,
          body: _buildContent(context, l),
        );
      },
    );
  }

  Widget _buildContent(BuildContext context, AppLocalizations l) {
    return switch (controller.behaviour) {
      Behaviour.loading => const Center(child: CircularProgressIndicator()),
      Behaviour.error =>
        controller.loadError != null
            ? _Message(
                text: controller.loadError!,
                action: TextButton(
                  onPressed: controller.load,
                  child: Text(l.commonRetry),
                ),
              )
            : ErrorPage(onRetry: controller.load),
      Behaviour.success => _buildList(context, l),
    };
  }

  Widget _buildList(BuildContext context, AppLocalizations l) {
    final items = controller.attachments;
    return RefreshIndicator(
      onRefresh: controller.load,
      child: ListView(
        // Espaço no fim para o FAB não cobrir o último Anexo.
        padding: EdgeInsets.fromLTRB(md, md, md, md + 72),
        children: [
          if (controller.preparing) ...[
            Text(l.attachmentPreparing, style: ITheme.styles.bodyLight()),
            SizedBox(height: xs),
            const LinearProgressIndicator(key: Key('attachment-preparing')),
          ],
          if (controller.uploading) ...[
            Text(
              l.attachmentUploading(
                ((controller.uploadProgress ?? 0) * 100).round(),
              ),
              style: ITheme.styles.bodyLight(),
            ),
            SizedBox(height: xs),
            LinearProgressIndicator(value: controller.uploadProgress),
          ],
          if (canEdit && _reader != null) ...[
            SizedBox(height: xs),
            Row(
              key: const Key('attachment-paste-hint'),
              children: [
                Icon(
                  Icons.content_paste,
                  size: 16,
                  color: ITheme.colors.cinza145,
                ),
                SizedBox(width: xs),
                Expanded(
                  child: Text(
                    l.attachmentPasteHint(_isApple ? '⌘V' : 'Ctrl+V'),
                    style: ITheme.styles.bodyLight(),
                  ),
                ),
              ],
            ),
          ],
          SizedBox(height: sm),
          if (items.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: md * 2),
              child: Center(
                child: Text(
                  l.attachmentsEmpty,
                  style: ITheme.styles.bodyLight(),
                ),
              ),
            ),
          for (final a in items) _buildItem(context, l, a),
        ],
      ),
    );
  }

  Widget _buildItem(
    BuildContext context,
    AppLocalizations l,
    AttachmentModel a,
  ) {
    final date = DateHelper.formatDateTime(a.enviadoEm);
    return Card(
      color: ITheme.colors.branco,
      child: ListTile(
        key: Key('attachment-${a.id}'),
        onTap: () => _open(context, a),
        leading: controller.openingId == a.id
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(
                a.isPdf ? Icons.picture_as_pdf : Icons.image_outlined,
                color: a.isPdf ? ITheme.colors.alizarin : ITheme.colors.primary,
              ),
        title: Text(a.nome, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${a.categoria.label(l)} · ${AttachmentModel.formatSize(a.tamanhoBytes)} · $date',
        ),
        trailing: canEdit
            ? PopupMenuButton<String>(
                key: Key('attachment-menu-${a.id}'),
                onSelected: (value) => value == 'rename'
                    ? _rename(context, a)
                    : _remove(context, a),
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'rename',
                    child: Text(l.attachmentRename),
                  ),
                  PopupMenuItem(
                    value: 'remove',
                    child: Text(l.attachmentRemove),
                  ),
                ],
              )
            : null,
      ),
    );
  }

  Future<void> _add(BuildContext context) async {
    final l = AppLocalizations.of(context)!;
    final source = ActiveAttachmentsTab.cameraAvailable
        ? await showModalBottomSheet<String>(
            context: context,
            builder: (context) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: const Icon(Icons.folder_open),
                    title: Text(l.attachmentPickFile),
                    onTap: () => Navigator.of(context).pop('file'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.photo_camera),
                    title: Text(l.attachmentTakePhoto),
                    onTap: () => Navigator.of(context).pop('camera'),
                  ),
                ],
              ),
            ),
          )
        : 'file';
    if (source == null || !context.mounted) return;

    final file = source == 'camera' ? await _takePhoto() : await _pickFile();
    if (file == null || !context.mounted) return;
    await _send(context, file);
  }

  /// Categoria → envio (compactação, limite e progresso ficam no controller).
  Future<void> _send(BuildContext context, PickedAttachmentFile file) async {
    final l = AppLocalizations.of(context)!;
    final category = await _askCategory(context, file.name);
    if (category == null || !context.mounted) return;

    await controller.upload(
      file,
      category,
      onSuccess: () {
        if (context.mounted) {
          SnackbarUtil.showSuccess(context, message: l.attachmentUploadSuccess);
        }
      },
      onError: (message) {
        if (context.mounted) SnackbarUtil.showError(context, message: message);
      },
    );
  }

  Future<PickedAttachmentFile?> _pickFile() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: AttachmentModel.allowedExtensions,
      withData: true,
    );
    final picked = result?.files.singleOrNull;
    final bytes = picked?.bytes;
    if (picked == null || bytes == null) return null;
    return PickedAttachmentFile(bytes: bytes, name: picked.name);
  }

  /// Foto em JPG (a qualidade < 100 faz o image_picker comprimir em JPEG). Já sai
  /// reduzida: `compressed` evita compactar de novo.
  Future<PickedAttachmentFile?> _takePhoto() async {
    final photo = await ImagePicker().pickImage(
      source: ImageSource.camera,
      imageQuality: 85,
      maxWidth: 2560,
      maxHeight: 2560,
    );
    if (photo == null) return null;
    final name =
        'foto_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.jpg';
    return PickedAttachmentFile(
      bytes: await photo.readAsBytes(),
      name: name,
      compressed: true,
    );
  }

  Future<AttachmentCategory?> _askCategory(
    BuildContext context,
    String fileName,
  ) {
    final l = AppLocalizations.of(context)!;
    return showDialog<AttachmentCategory>(
      context: context,
      builder: (context) {
        AttachmentCategory? selected;
        return StatefulBuilder(
          builder: (context, setState) => AlertDialog(
            title: Text(l.attachmentCategoryTitle),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(fileName, style: ITheme.styles.bodyLight()),
                SizedBox(height: sm),
                RadioGroup<AttachmentCategory>(
                  groupValue: selected,
                  onChanged: (v) => setState(() => selected = v),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final c in AttachmentCategory.values)
                        RadioListTile<AttachmentCategory>(
                          contentPadding: EdgeInsets.zero,
                          value: c,
                          title: Text(c.label(l)),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l.commonCancel),
              ),
              FilledButton(
                onPressed: selected == null
                    ? null
                    : () => Navigator.of(context).pop(selected),
                child: Text(l.attachmentSend),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _open(BuildContext context, AttachmentModel a) async {
    final bytes = await controller.loadContent(
      a,
      onError: (message) {
        if (context.mounted) SnackbarUtil.showError(context, message: message);
      },
    );
    if (bytes == null || !context.mounted) return;
    final open = widget.openViewer;
    if (open != null) {
      open(context, a, bytes);
    } else {
      context.pushNamed(
        'attachment-viewer',
        extra: {'attachment': a, 'bytes': bytes},
      );
    }
  }

  Future<void> _rename(BuildContext context, AttachmentModel a) async {
    final l = AppLocalizations.of(context)!;
    final name = await showDialog<String>(
      context: context,
      builder: (context) => _RenameDialog(initialName: a.nome),
    );
    if (name == null || name.trim() == a.nome || !context.mounted) return;
    await controller.rename(
      a,
      name,
      onSuccess: () {
        if (context.mounted) {
          SnackbarUtil.showSuccess(context, message: l.attachmentRenameSuccess);
        }
      },
      onError: (message) {
        if (context.mounted) SnackbarUtil.showError(context, message: message);
      },
    );
  }

  Future<void> _remove(BuildContext context, AttachmentModel a) async {
    final l = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.attachmentRemoveConfirmTitle),
        content: Text(l.attachmentRemoveConfirmMessage(a.nome)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.attachmentRemove),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await controller.remove(
      a,
      onSuccess: () {
        if (context.mounted) {
          SnackbarUtil.showSuccess(context, message: l.attachmentRemoveSuccess);
        }
      },
      onError: (message) {
        if (context.mounted) SnackbarUtil.showError(context, message: message);
      },
    );
  }
}

/// Diálogo de renomear: dono do [TextEditingController], descartado só quando o
/// diálogo sai da árvore (depois da animação de saída).
class _RenameDialog extends StatefulWidget {
  final String initialName;
  const _RenameDialog({required this.initialName});

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _text = TextEditingController(text: widget.initialName);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l.attachmentRename),
      content: TextField(
        controller: _text,
        autofocus: true,
        maxLength: 255,
        decoration: InputDecoration(labelText: l.attachmentFileName),
        onSubmitted: (v) => Navigator.of(context).pop(v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_text.text),
          child: Text(l.commonSave),
        ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  final String text;
  final Widget action;
  const _Message({required this.text, required this.action});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              text,
              textAlign: TextAlign.center,
              style: ITheme.styles.bodyLight(),
            ),
            SizedBox(height: sm),
            action,
          ],
        ),
      ),
    );
  }
}
