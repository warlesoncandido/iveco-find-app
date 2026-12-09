import 'package:flutter/material.dart';
import 'package:iveco_find/l10n/app_localizations.dart';
import 'package:get_it/get_it.dart';
import 'package:iveco_find/src/core/pais/pais_controller.dart';
import 'package:iveco_find/src/modules/home/controllers/home_controller.dart';
import 'package:iveco_find/src/shared/enums/permission.dart';
import 'package:go_router/go_router.dart';
import 'package:iveco_find/src/core/theme/spaccing.dart';
import 'package:iveco_find/src/modules/home/pages/actives/components/active_card_component.dart';
import 'package:iveco_find/src/modules/home/pages/actives/controllers/actives_controller.dart';
import 'package:iveco_find/src/shared/components/i_pagination.dart';
import 'package:iveco_find/src/shared/components/i_select.dart';
import 'package:iveco_find/src/shared/components/i_text_field.dart';
import 'package:iveco_find/src/shared/enums/active_status.dart';
import 'package:iveco_find/src/shared/pages/error_page.dart';
import 'package:iveco_find/src/shared/repositories/active_repository.dart';
import 'package:iveco_find/src/shared/utils/behaviour_page.dart';
import 'package:iveco_find/src/shared/utils/helpers/platform_helper.dart';
import 'package:iveco_find/src/shared/utils/helpers/public_url_helper.dart';
import 'package:iveco_find/src/shared/utils/messegers/snackbar_util.dart';

class ActivesPage extends StatefulWidget {
  const ActivesPage({super.key});

  @override
  State<ActivesPage> createState() => _ActivesPageState();
}

class _ActivesPageState extends State<ActivesPage> {
  final controller = GetIt.instance.get<ActivesController>();

  /// Recebe o texto lido do QR quando não é etiqueta de Ativo. Começa com a
  /// busca atual porque o controller (singleton) guarda a `query` entre visitas.
  late final _searchController = TextEditingController(text: controller.query);

  /// Botões de cadastrar/editar só para quem tem `ativos:escrever` (senão a API dá 403).
  bool get _canManage =>
      GetIt.instance.get<HomeController>().can(Permission.ativosEscrever);

  @override
  void initState() {
    controller.loadActives();
    super.initState();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Abre o leitor: etiqueta de Ativo vai direto aos detalhes; qualquer outro
  /// texto vai para o campo de pesquisa, com busca imediata.
  Future<void> _scanQr() async {
    final lido = await context.pushNamed<String>('qr-scanner');
    if (!mounted || lido == null || lido.isEmpty) return;
    final id = PublicUrl.idDoAtivo(lido);
    if (id != null) {
      await _openScanned(id);
      return;
    }
    _searchController.text = lido;
    controller.searchNow(lido);
  }

  /// Confere o Ativo lido antes de abrir a ficha: do país, abre; de outro
  /// país, oferece a troca; inexistente, avisa e fica em Ativos.
  Future<void> _openScanned(String id) async {
    final result = await controller.repository.getActive(id);
    if (!mounted) return;
    final failure = result.fold((l) => l, (r) => null);
    if (failure == null) {
      await _openDetails(id);
      return;
    }
    if (failure.code == ActiveRepository.otherCountry) {
      await _offerPaisSwitch(id, failure.pais);
      return;
    }
    final l = AppLocalizations.of(context)!;
    SnackbarUtil.showError(
      context,
      message: failure.code == ActiveRepository.notFound
          ? l.activeNotFound
          : failure.message ?? l.activeFetchError,
    );
  }

  /// Ativo de outro país: pergunta se troca. A troca é a mesma de
  /// Configurações (descarta os dados e recria a Home); depois abre a ficha.
  Future<void> _offerPaisSwitch(String id, String? codigo) async {
    final l = AppLocalizations.of(context)!;
    final paisController = GetIt.instance.get<PaisController>();
    if (paisController.paises.isEmpty && !await paisController.loadPaises()) {
      if (!mounted) return;
      SnackbarUtil.showError(
        context,
        message: paisController.failure?.message ?? l.paisFetchError,
      );
      return;
    }
    if (!mounted) return;
    final pais = paisController.paises
        .where((p) => p.codigo == codigo)
        .firstOrNull;
    if (pais == null) {
      SnackbarUtil.showError(context, message: l.activeOtherPaisUnknown);
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.activeOtherPaisTitle),
        content: Text(l.activeOtherPaisMessage(pais.codigo, pais.nome)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.activeOtherPaisSwitch),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    // Guardado antes da troca: a Home (e esta página) é recriada logo depois.
    final router = GoRouter.of(context);
    await paisController.switchTo(pais);
    router.goNamed('/home');
    router.pushNamed('active-details', extra: id);
  }

  Future<void> _openDetails(String id) async {
    await context.pushNamed('active-details', extra: id);
    controller.loadActives();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, value) {
        final l = AppLocalizations.of(context)!;
        return Scaffold(
          floatingActionButton: !_canManage
              ? SizedBox.shrink()
              : FloatingActionButton(
                  onPressed: () async {
                    final result = await context.pushNamed(
                      'add-or-edit-active',
                    );
                    if (result is String) {
                      controller.loadActives();
                      _openDetails(result);
                    }
                  },
                  child: Icon(Icons.add),
                ),
          bottomNavigationBar: controller.pagination != null
              ? IPagination(
                  currentPage: controller.currentPage,
                  totalPage: controller.pagination!.calculateTotalPages,
                  onTapPage: controller.setCurrentPage,
                )
              : SizedBox.shrink(),
          body: Padding(
            padding: EdgeInsets.all(md),
            child: Column(
              spacing: md,
              children: [
                Wrap(
                  spacing: md,
                  runSpacing: md,
                  children: [
                    SizedBox(
                      width: 400,
                      child: ITextField(
                        controller: _searchController,
                        label: l.activesSearch,
                        suffixIcon: Icon(Icons.search),
                        onChanged: controller.search,
                      ),
                    ),
                    if (PlatformHelper.hasQrScanner)
                      IconButton.outlined(
                        key: const Key('actives-qr-scanner'),
                        tooltip: l.qrScannerTooltip,
                        icon: const Icon(Icons.qr_code_scanner),
                        onPressed: _scanQr,
                      ),
                    SizedBox(
                      width: 220,
                      child: ISelect<ActiveStatus?>(
                        label: l.commonStatus,
                        value: controller.status,
                        items: [null, ...ActiveStatus.values],
                        itemLabel: (item) => item?.label(l) ?? l.commonAll,
                        onChanged: controller.changeStatus,
                      ),
                    ),
                  ],
                ),
                Expanded(
                  child: switch (controller.behaviourPage) {
                    Behaviour.loading => Center(
                      child: CircularProgressIndicator(),
                    ),
                    Behaviour.error => ErrorPage(
                      onRetry: controller.loadActives,
                    ),
                    Behaviour.success =>
                      controller.actives.isEmpty
                          ? Center(child: Text(l.activesEmpty))
                          : ListView.builder(
                              itemCount: controller.actives.length,
                              itemBuilder: (context, index) {
                                final item = controller.actives[index];
                                return ActiveCardComponent(
                                  item: item,
                                  onTap: () => _openDetails(item.id),
                                );
                              },
                            ),
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
