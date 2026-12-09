import 'package:flutter/material.dart';
import 'package:iveco_find/l10n/app_localizations.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:iveco_find/src/core/theme/spaccing.dart';
import 'package:iveco_find/src/modules/home/pages/supplier/controllers/add_or_edit_supplier_controller.dart';
import 'package:iveco_find/src/shared/components/i_button.dart';
import 'package:iveco_find/src/shared/components/i_switch.dart';
import 'package:iveco_find/src/shared/components/i_text_field.dart';
import 'package:iveco_find/src/shared/models/supplier_model.dart';
import 'package:iveco_find/src/shared/utils/behaviour_page.dart';
import 'package:iveco_find/src/shared/utils/documento_fiscal.dart';
import 'package:iveco_find/src/shared/utils/formatters/phone_formatter.dart';
import 'package:iveco_find/src/shared/utils/messegers/snackbar_util.dart';

class AddOrEditSupplierPage extends StatefulWidget {
  final SupplierModel? supplier;
  const AddOrEditSupplierPage({super.key, this.supplier});

  @override
  State<AddOrEditSupplierPage> createState() => _AddOrEditSupplierPageState();
}

class _AddOrEditSupplierPageState extends State<AddOrEditSupplierPage> {
  final controller = GetIt.instance.get<AddOrEditSupplierController>();

  @override
  void initState() {
    controller.fillFields(widget.supplier);
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, child) {
        final l = AppLocalizations.of(context)!;
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              onPressed: () {
                controller.clearFields();
                context.pop(false);
              },
              icon: Icon(Icons.arrow_back),
            ),
            title: Text(
              controller.supplier != null
                  ? l.supplierFormEditTitle
                  : l.supplierFormCreateTitle,
            ),
          ),
          body: Padding(
            padding: EdgeInsetsGeometry.all(md),
            child: Form(
              key: controller.formKey,
              child: Column(
                spacing: md,
                children: [
                  ITextField(
                    label: l.supplierName,
                    controller: controller.nameController,
                    validator: (value) {
                      if (value!.isEmpty) {
                        return l.commonRequiredField;
                      }
                      return null;
                    },
                  ),
                  _documentField(l),
                  ITextField(
                    label: l.supplierPhone,
                    controller: controller.phoneController,
                    inputFormatters: [PhoneInputFormatter()],
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return l.commonRequiredField;
                      }

                      final cleanPhone = value.replaceAll(RegExp(r'\D'), '');

                      if (cleanPhone.length < 10 || cleanPhone.length > 11) {
                        return l.supplierPhoneInvalid;
                      }

                      return null;
                    },
                  ),
                  if (controller.supplier != null)
                    ISwitch(
                      value: controller.active,
                      onChanged: controller.changeActive,
                      label: l.commonActive,
                    ),
                ],
              ),
            ),
          ),
          bottomNavigationBar: Padding(
            padding: EdgeInsets.all(md),
            child: IButton.primary(
              text: controller.supplier != null
                  ? l.commonEdit
                  : l.commonRegister,
              isLoading: controller.behaviour == Behaviour.loading,
              onTap: () {
                if (controller.formKey.currentState!.validate()) {
                  controller.saveSupplier(
                    onSuccess: () {
                      SnackbarUtil.showSuccess(
                        context,
                        message: controller.supplier != null
                            ? l.commonUpdatedSuccess
                            : l.commonCreatedSuccess,
                      );
                      controller.clearFields();
                      context.pop(true);
                    },
                    onError: (message) {
                      SnackbarUtil.showError(context, message: message);
                    },
                  );
                }
              },
            ),
          ),
        );
      },
    );
  }

  /// Documento fiscal pelo tipo do país atual: rótulo, máscara e validação.
  Widget _documentField(AppLocalizations l) {
    final tipo = controller.documentType;
    final label = tipo.isEmpty ? l.fieldDocumentoFiscal : tipo;
    final formatter = DocumentoFiscal.inputFormatter(tipo);
    return ITextField(
      key: const Key('supplier-document'),
      label: l.supplierCnpj(label),
      controller: controller.documentController,
      inputFormatters: [?formatter],
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return l.commonRequiredField;
        }
        if (!DocumentoFiscal.isValid(tipo, value)) {
          return l.supplierCnpjInvalid(label);
        }
        return null;
      },
    );
  }
}
