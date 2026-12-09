import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:iveco_find/src/core/pais/pais_controller.dart';
import 'package:iveco_find/src/modules/home/pages/home_page.dart';

final homeModule = GoRoute(
  name: '/home',
  path: '/home',
  // Sem país da sessão (início a frio, recarga na web, link direto), a Home
  // chamaria rotas por país sem `X-Pais`: volta ao login, que restaura o país
  // salvo ou abre a escolha.
  redirect: (context, state) =>
      GetIt.instance.get<PaisController>().codigo == null ? '/' : null,
  builder: (context, state) {
    final pais = GetIt.instance.get<PaisController>();
    // A cada troca de país a Home é recriada: as páginas pegam os controllers
    // novos (recriados em `Injections.resetCountryData`) e recarregam do zero.
    return ListenableBuilder(
      listenable: pais,
      builder: (context, _) =>
          HomePage(key: ValueKey('home-${pais.generation}')),
    );
  },
);
