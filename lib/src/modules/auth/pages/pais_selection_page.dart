import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:iveco_find/l10n/app_localizations.dart';
import 'package:iveco_find/src/core/images.dart';
import 'package:iveco_find/src/core/pais/pais_controller.dart';
import 'package:iveco_find/src/core/pais/pais_flag.dart';
import 'package:iveco_find/src/core/pais/pais_model.dart';
import 'package:iveco_find/src/core/theme/i_theme.dart';
import 'package:iveco_find/src/core/theme/spaccing.dart';
import 'package:iveco_find/src/shared/components/i_button.dart';

/// "Onde você quer entrar?": depois de todo login (e da troca obrigatória de
/// senha), e na reabertura sem país salvo válido. Sem a lista de `/paises`, não
/// deixa seguir para a Home.
class PaisSelectionPage extends StatefulWidget {
  /// Opcional (testes); por padrão vem do GetIt.
  final PaisController? controller;

  /// Depois da escolha; por padrão abre a Home.
  final VoidCallback? onSelected;

  const PaisSelectionPage({super.key, this.controller, this.onSelected});

  @override
  State<PaisSelectionPage> createState() => _PaisSelectionPageState();
}

class _PaisSelectionPageState extends State<PaisSelectionPage> {
  late final PaisController controller =
      widget.controller ?? GetIt.instance.get<PaisController>();

  /// Escolha na tela; começa na última escolha (se ainda válida).
  String? _selected;

  @override
  void initState() {
    super.initState();
    // Depois do frame: o `loadPaises` notifica na hora (não durante o build).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    final ok = await controller.loadPaises();
    if (!mounted || !ok) return;
    setState(() => _selected ??= controller.saved?.codigo);
  }

  PaisModel? get _selectedPais {
    for (final pais in controller.paises) {
      if (pais.codigo == _selected) return pais;
    }
    return null;
  }

  /// Entrando (um toque só: o segundo é ignorado e o botão fica desabilitado).
  bool _submitting = false;

  Future<void> _confirm() async {
    final pais = _selectedPais;
    if (pais == null || _submitting) return;
    setState(() => _submitting = true);
    await controller.select(pais);
    if (!mounted) return;
    final onSelected = widget.onSelected;
    if (onSelected != null) {
      onSelected();
    } else {
      context.pushReplacementNamed('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(md),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: ListenableBuilder(
                listenable: controller,
                builder: (context, _) {
                  return Column(
                    spacing: md,
                    children: [
                      Image.asset(
                        IvecoImages.logo,
                        width: 200,
                        errorBuilder: (context, error, stackTrace) =>
                            const SizedBox.shrink(),
                      ),
                      Text(l.paisSelectTitle, style: ITheme.styles.bodyBold()),
                      Text(
                        l.paisSelectDescription,
                        textAlign: TextAlign.center,
                        style: ITheme.styles.bodyLight(
                          color: ITheme.colors.cinza145,
                        ),
                      ),
                      ..._content(l),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _content(AppLocalizations l) {
    if (controller.isLoading) {
      return const [CircularProgressIndicator()];
    }
    final failure = controller.failure;
    if (failure != null || controller.paises.isEmpty) {
      return [
        Text(
          failure?.message ?? l.paisFetchError,
          textAlign: TextAlign.center,
          style: ITheme.styles.bodyLight(color: ITheme.colors.alizarin),
        ),
        SizedBox(
          width: double.infinity,
          child: IButton.primary(text: l.paisRetry, onTap: _load),
        ),
      ];
    }
    return [
      Card(
        color: ITheme.colors.branco,
        child: RadioGroup<String>(
          groupValue: _selected,
          onChanged: (value) => setState(() => _selected = value),
          child: Column(
            children: [
              for (final pais in controller.paises)
                RadioListTile<String>(
                  value: pais.codigo,
                  secondary: PaisFlag(codigo: pais.codigo),
                  title: Text(pais.nome),
                ),
            ],
          ),
        ),
      ),
      SizedBox(
        width: double.infinity,
        child: IButton.primary(
          text: l.paisSelectConfirm,
          isDisabled: _selected == null || _submitting,
          onTap: _confirm,
        ),
      ),
    ];
  }
}
