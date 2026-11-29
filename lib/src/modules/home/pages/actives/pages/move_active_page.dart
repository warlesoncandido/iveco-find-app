import 'package:flutter/material.dart';
import 'package:iveco_find/l10n/app_localizations.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:iveco_find/src/core/theme/i_theme.dart';
import 'package:iveco_find/src/core/theme/spaccing.dart';
import 'package:iveco_find/src/modules/home/pages/actives/components/active_status_tag.dart';
import 'package:iveco_find/src/modules/home/pages/actives/controllers/move_active_controller.dart';
import 'package:iveco_find/src/shared/components/i_button.dart';
import 'package:iveco_find/src/shared/components/i_select.dart';
import 'package:iveco_find/src/shared/components/i_text_field.dart';
import 'package:iveco_find/src/shared/models/active_model.dart';
import 'package:iveco_find/src/shared/models/active_summary_model.dart';
import 'package:iveco_find/src/shared/models/ref_model.dart';
import 'package:iveco_find/src/shared/models/valid_movement_model.dart';
import 'package:iveco_find/src/shared/utils/behaviour_page.dart';
import 'package:iveco_find/src/shared/utils/messegers/snackbar_util.dart';

class MoveActivePage extends StatefulWidget {
  final ActiveModel active;
  final List<ValidMovementModel> movements;
  const MoveActivePage({
    super.key,
    required this.active,
    required this.movements,
  });

  @override
  State<MoveActivePage> createState() => _MoveActivePageState();
}

class _MoveActivePageState extends State<MoveActivePage> {
  final controller = GetIt.instance.get<MoveActiveController>();

  @override
  void initState() {
    controller.init(widget.active, widget.movements);
    super.initState();
  }

  bool _sameRef(RefModel a, RefModel b) => a.id == b.id;

  /// Kit com ferramentas em uso por outro Kit: pergunta se segue sem elas.
  /// Devolve `true` para seguir (OK) e `false` para cancelar a movimentação.
  Future<bool> _confirmItemsInUse(AppLocalizations l) async {
    final inUse = controller.heldByOtherKitItems;
    if (inUse.isEmpty) return true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.moveKitInUseTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: sm,
            children: [
              Text(l.moveKitInUseMessage(inUse.length)),
              for (final item in inUse)
                Text(
                  l.moveKitInUseItem(
                    '${item.codigoInterno} · ${item.nome}',
                    item.kitPosse!.codigoInterno,
                  ),
                  style: ITheme.styles.bodyBold(),
                ),
              Text(l.moveKitInUseQuestion),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.commonOk),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _submit(AppLocalizations l) async {
    if (!controller.formKey.currentState!.validate()) return;
    if (!await _confirmItemsInUse(l) || !mounted) return;
    await controller.save(
      onSuccess: (leftBehind) {
        if (!mounted) return;
        SnackbarUtil.showSuccess(
          context,
          message: leftBehind > 0
              ? l.moveSuccessKitLeftBehind(leftBehind)
              : l.moveSuccess,
        );
        context.pop(true);
      },
      onError: (message) {
        if (!mounted) return;
        SnackbarUtil.showError(context, message: message);
      },
    );
  }

  Widget _buildItemRow(ActiveSummaryModel item, {String? trailingText}) {
    return Row(
      spacing: sm,
      children: [
        Expanded(
          child: Text(
            '${item.codigoInterno} · ${item.nome}',
            style: ITheme.styles.bodySmallRegular(),
          ),
        ),
        if (trailingText != null)
          Text(
            trailingText,
            style: ITheme.styles.bodySmallRegular(color: ITheme.colors.cinza90),
          )
        else
          ActiveStatusTag(status: item.status),
      ],
    );
  }

  /// Kit: quantos itens acompanharão, quais estão em uso por outro Kit e
  /// quais ficam para trás.
  Widget _buildKitNotice(AppLocalizations l) {
    final leftBehind = controller.leftBehindItems;
    final inUse = controller.heldByOtherKitItems;
    return Card(
      color: ITheme.colors.primary.withValues(alpha: 0.08),
      child: Padding(
        padding: EdgeInsets.all(md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: xs,
          children: [
            Row(
              children: [
                Icon(Icons.inventory_2, color: ITheme.colors.primary),
                SizedBox(width: sm),
                Expanded(
                  child: Text(
                    l.moveKitItemsFollow(controller.followingItems.length),
                    style: ITheme.styles.bodyBold(),
                  ),
                ),
              ],
            ),
            if (inUse.isNotEmpty) ...[
              Text(
                l.moveKitItemsInUse,
                style: ITheme.styles.bodySmallRegular(
                  color: ITheme.colors.cinza90,
                ),
              ),
              for (final item in inUse)
                _buildItemRow(
                  item,
                  trailingText: l.kitItemInUseBy(item.kitPosse!.codigoInterno),
                ),
            ],
            if (leftBehind.isNotEmpty) ...[
              Text(
                l.moveKitItemsLeftBehind,
                style: ITheme.styles.bodySmallRegular(
                  color: ITheme.colors.cinza90,
                ),
              ),
              for (final item in leftBehind) _buildItemRow(item),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, value) {
        final movement = controller.movement;
        final l = AppLocalizations.of(context)!;
        return Scaffold(
          appBar: AppBar(title: Text(l.moveTitle)),
          body: SingleChildScrollView(
            padding: EdgeInsets.all(md),
            child: Form(
              key: controller.formKey,
              child: Column(
                spacing: md,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${widget.active.codigoInterno} · ${widget.active.nome}',
                    style: ITheme.styles.bodyBold(),
                  ),
                  Text(
                    l.moveCurrentLocation(
                      '${widget.active.setor.nome} (${widget.active.localidade.nome})',
                    ),
                    style: ITheme.styles.bodySmallRegular(
                      color: ITheme.colors.cinza90,
                    ),
                  ),
                  ISelect<ValidMovementModel>(
                    label: l.moveMovement,
                    items: controller.movements,
                    value: movement,
                    itemLabel: (e) => e.tipo.label(l),
                    onChanged: controller.changeMovement,
                    validator: (value) =>
                        value == null ? l.commonRequiredField : null,
                  ),
                  if (movement != null)
                    Row(
                      children: [
                        Text(
                          l.moveStatusAfter,
                          style: ITheme.styles.bodySmallRegular(),
                        ),
                        ActiveStatusTag(status: movement.statusDestino),
                      ],
                    ),
                  if (widget.active.items.isNotEmpty) _buildKitNotice(l),
                  if (controller.showSection) ...[
                    ISelect<RefModel>(
                      label: l.moveDestinationLocality,
                      items: controller.locations,
                      value: controller.location,
                      compare: _sameRef,
                      itemLabel: (e) => e.nome,
                      onChanged: controller.changeLocation,
                    ),
                    ISelect<RefModel>(
                      label: controller.sectionRequired
                          ? l.moveDestinationSectionRequired
                          : l.moveDestinationSectionOptional,
                      items: controller.sections,
                      value: controller.section,
                      compare: _sameRef,
                      itemLabel: (e) => e.nome,
                      onChanged: controller.changeSection,
                      validator: controller.validateSection,
                      enabled: controller.location != null,
                    ),
                  ],
                  ITextField(
                    label: l.fieldResponsible,
                    controller: controller.responsibleController,
                  ),
                  ITextField(
                    label: movement?.exigeObservacao == true
                        ? l.moveObservationRequired
                        : l.moveObservation,
                    controller: controller.observationController,
                    maxLines: 3,
                    validator: (value) {
                      if (movement?.exigeObservacao == true &&
                          (value == null || value.trim().isEmpty)) {
                        return l.commonRequiredField;
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ),
          bottomNavigationBar: Padding(
            padding: EdgeInsets.all(md),
            child: IButton.primary(
              isLoading: controller.behaviour == Behaviour.loading,
              text: l.moveSubmit,
              onTap: () => _submit(l),
            ),
          ),
        );
      },
    );
  }
}
