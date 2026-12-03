import 'package:go_router/go_router.dart';
import 'package:iveco_find/src/modules/home/pages/inventory/pages/inventories_page.dart';
import 'package:iveco_find/src/modules/home/pages/inventory/pages/inventory_details_page.dart';

final inventoryModule = GoRoute(
  path: '/inventory',
  name: 'inventory',
  builder: (context, state) => const InventoriesPage(),
  routes: [
    GoRoute(
      name: 'inventory-details',
      path: '/inventory-details',
      builder: (context, state) =>
          InventoryDetailsPage(inventoryId: state.extra as String),
    ),
  ],
);
