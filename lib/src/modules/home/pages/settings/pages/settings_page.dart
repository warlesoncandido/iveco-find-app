import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:iveco_find/l10n/app_localizations.dart';
import 'package:iveco_find/src/core/l10n/locale_controller.dart';
import 'package:iveco_find/src/core/pais/pais_controller.dart';
import 'package:iveco_find/src/core/pais/pais_flag.dart';
import 'package:iveco_find/src/core/theme/i_theme.dart';
import 'package:iveco_find/src/core/theme/spaccing.dart';

/// Configurações do app: idioma e país. Visível para todos os perfis.
class SettingsPage extends StatelessWidget {
  /// Opcional (testes); por padrão vem do GetIt.
  final LocaleController? controller;

  /// Opcional (testes); por padrão vem do GetIt, se registrado.
  final PaisController? paisController;

  /// Depois da troca de país; por padrão volta para a Home do novo país.
  final VoidCallback? onPaisSwitched;

  const SettingsPage({
    super.key,
    this.controller,
    this.paisController,
    this.onPaisSwitched,
  });

  /// Nome de cada idioma na própria língua.
  static String languageName(AppLocalizations l, Locale locale) =>
      switch (locale.languageCode) {
        'es' => l.languageSpanish,
        _ => l.languagePortugueseBrazil,
      };

  @override
  Widget build(BuildContext context) {
    final localeController =
        controller ?? GetIt.instance.get<LocaleController>();
    final l = AppLocalizations.of(context)!;
    final pais =
        paisController ??
        (GetIt.instance.isRegistered<PaisController>()
            ? GetIt.instance.get<PaisController>()
            : null);
    return ListenableBuilder(
      listenable: localeController,
      builder: (context, _) {
        return Scaffold(
          body: ListView(
            padding: EdgeInsets.all(md),
            children: [
              Text(l.settingsTitle, style: ITheme.styles.titleBold()),
              SizedBox(height: md),
              Card(
                color: ITheme.colors.branco,
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: sm),
                  child: RadioGroup<Locale>(
                    groupValue: localeController.locale,
                    onChanged: (value) {
                      if (value != null) localeController.setLocale(value);
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ListTile(
                          leading: Icon(Icons.language),
                          title: Text(
                            l.settingsLanguageSection,
                            style: ITheme.styles.bodyBold(),
                          ),
                          subtitle: Text(l.settingsLanguageDescription),
                        ),
                        for (final locale in LocaleController.supportedLocales)
                          RadioListTile<Locale>(
                            value: locale,
                            title: Text(languageName(l, locale)),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (pais != null) ...[
                SizedBox(height: md),
                _PaisCard(controller: pais, onSwitched: onPaisSwitched),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Troca de país sem novo login: descarta os dados do país anterior e volta
/// para a Home do novo país.
class _PaisCard extends StatefulWidget {
  final PaisController controller;
  final VoidCallback? onSwitched;

  const _PaisCard({required this.controller, this.onSwitched});

  @override
  State<_PaisCard> createState() => _PaisCardState();
}

class _PaisCardState extends State<_PaisCard> {
  PaisController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    // Normalmente a lista já veio na escolha do país. Depois do frame: o
    // `loadPaises` notifica na hora, e a rota da Home escuta o PaisController.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (controller.paises.isEmpty && !controller.isLoading) {
        controller.loadPaises();
      }
    });
  }

  Future<void> _switch(String? codigo) async {
    if (codigo == null || codigo == controller.codigo) return;
    final pais = controller.paises.where((p) => p.codigo == codigo).firstOrNull;
    if (pais == null) return;
    final onSwitched = widget.onSwitched;
    // Guardado antes da troca: a Home (e esta página) é recriada logo depois.
    final router = onSwitched == null ? GoRouter.maybeOf(context) : null;
    await controller.switchTo(pais);
    if (onSwitched != null) {
      onSwitched();
    } else {
      router?.goNamed('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return Card(
          color: ITheme.colors.branco,
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: sm),
            child: RadioGroup<String>(
              groupValue: controller.codigo,
              onChanged: _switch,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ListTile(
                    leading: Icon(Icons.public),
                    title: Text(
                      l.settingsPaisSection,
                      style: ITheme.styles.bodyBold(),
                    ),
                    subtitle: Text(l.settingsPaisDescription),
                  ),
                  if (controller.isLoading)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (controller.paises.isEmpty)
                    ListTile(
                      title: Text(
                        controller.failure?.message ?? l.paisFetchError,
                      ),
                      trailing: TextButton(
                        onPressed: controller.loadPaises,
                        child: Text(l.paisRetry),
                      ),
                    )
                  else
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
        );
      },
    );
  }
}
