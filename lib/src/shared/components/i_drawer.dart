import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iveco_find/l10n/app_localizations.dart';
import 'package:iveco_find/src/core/pais/pais_controller.dart';
import 'package:iveco_find/src/core/pais/pais_flag.dart';
import 'package:iveco_find/src/core/theme/i_theme.dart';
import 'package:iveco_find/src/modules/home/controllers/home_controller.dart';
import 'package:iveco_find/src/shared/enums/permission.dart';
import 'package:iveco_find/src/shared/utils/helpers/screen_helper.dart';

const _items = [
  (
    index: 0,
    title: _drawerDashboard,
    icon: Icons.dashboard,
    permission: Permission.ativosLer,
  ),
  (
    index: 1,
    title: _drawerActives,
    icon: Icons.inventory,
    permission: Permission.ativosLer,
  ),
  (
    index: inventoriesPageIndex,
    title: _drawerInventories,
    icon: Icons.fact_check,
    permission: Permission.inventarioExecutar,
  ),
  (
    index: 3,
    title: _drawerTypes,
    icon: Icons.type_specimen,
    permission: Permission.cadastrosLer,
  ),
  (
    index: 4,
    title: _drawerSuppliers,
    icon: Icons.supervised_user_circle_rounded,
    permission: Permission.cadastrosLer,
  ),
  (
    index: 5,
    title: _drawerLocations,
    icon: Icons.location_on,
    permission: Permission.cadastrosLer,
  ),
  (
    index: 6,
    title: _drawerUsers,
    icon: Icons.manage_accounts,
    permission: Permission.usuariosGerir,
  ),
];

String _drawerDashboard(AppLocalizations l) => l.drawerDashboard;
String _drawerActives(AppLocalizations l) => l.drawerActives;
String _drawerInventories(AppLocalizations l) => l.drawerInventories;
String _drawerTypes(AppLocalizations l) => l.drawerTypes;
String _drawerSuppliers(AppLocalizations l) => l.drawerSuppliers;
String _drawerLocations(AppLocalizations l) => l.drawerLocations;
String _drawerUsers(AppLocalizations l) => l.drawerUsers;

/// Índice da página de Configurações no PageView da Home (sem permissão: todos veem).
const settingsPageIndex = 7;

/// Índice da página de Inventários no PageView da Home (depois de Configurações,
/// que não muda de lugar).
const inventoriesPageIndex = 8;

class IDrawerComponent extends StatefulWidget {
  final HomeController controller;

  /// Opcional (testes); por padrão vem do GetIt, se registrado.
  final PaisController? paisController;
  const IDrawerComponent({
    super.key,
    required this.controller,
    this.paisController,
  });

  @override
  State<IDrawerComponent> createState() => _IDrawerComponentState();
}

class _IDrawerComponentState extends State<IDrawerComponent> {
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, child) {
        final l = AppLocalizations.of(context)!;
        return Drawer(
          backgroundColor: ITheme.colors.primary,
          child: Column(
            children: [
              // Itens rolam quando a tela é baixa (ex.: celular deitado); Configurações
              // e Sair ficam sempre no rodapé.
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    Container(
                      height: 100,
                      color: ITheme.colors.primary,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: 8,
                        children: [
                          Text(
                            l.appHeader,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                            ),
                          ),
                          // País da sessão (bandeira + nome).
                          PaisBadge(
                            controller: widget.paisController,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                    // Cada item só aparece para quem tem a permissão de leitura da tela
                    // (mesma matriz da API). Os índices seguem as páginas do PageView.
                    for (final item in _items)
                      if (widget.controller.can(item.permission))
                        IDrawerItem(
                          selected:
                              widget.controller.selectedIndex == item.index,
                          onTap: () {
                            if (ScreenHelper.isMobile(context)) {
                              context.pop();
                            }
                            widget.controller.setSelectedIndex(item.index);
                          },
                          title: item.title(l),
                          icon: item.icon,
                        ),
                  ],
                ),
              ),
              IDrawerItem(
                selected: widget.controller.selectedIndex == settingsPageIndex,
                onTap: () {
                  if (ScreenHelper.isMobile(context)) {
                    context.pop();
                  }
                  widget.controller.setSelectedIndex(settingsPageIndex);
                },
                title: l.drawerSettings,
                icon: Icons.settings,
              ),
              IDrawerItem(
                selected: widget.controller.selectedIndex == 20,
                onTap: () => widget.controller.logout(
                  onSuccess: () {
                    context.pop();
                  },
                ),
                title: l.commonLogout,
                icon: Icons.exit_to_app,
              ),
            ],
          ),
        );
      },
    );
  }
}

class IDrawerItem extends StatelessWidget {
  final bool selected;
  final VoidCallback onTap;
  final String title;
  final IconData icon;
  const IDrawerItem({
    super.key,
    required this.selected,
    required this.onTap,
    required this.title,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: selected ? ITheme.colors.background : ITheme.colors.primary,
      child: ListTile(
        leading: Icon(
          icon,
          color: selected ? ITheme.colors.primary : ITheme.colors.background,
        ),
        title: Text(
          title,
          style: TextStyle(
            color: selected ? ITheme.colors.primary : ITheme.colors.background,
          ),
        ),

        onTap: onTap,
      ),
    );
  }
}
