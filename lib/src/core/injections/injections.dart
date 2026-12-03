import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';
import 'package:iveco_find/src/core/l10n/locale_controller.dart';
import 'package:iveco_find/src/core/services/dio_client.dart';
import 'package:iveco_find/src/core/services/i_local_storage.dart';
import 'package:iveco_find/src/modules/auth/controllers/auth_controller.dart';
import 'package:iveco_find/src/modules/auth/controllers/change_password_controller.dart';
import 'package:iveco_find/src/modules/home/controllers/home_controller.dart';
import 'package:iveco_find/src/modules/home/pages/dashboard/controllers/dashboard_controller.dart';
import 'package:iveco_find/src/modules/home/pages/actives/controllers/active_attachments_controller.dart';
import 'package:iveco_find/src/modules/home/pages/actives/controllers/active_details_controller.dart';
import 'package:iveco_find/src/modules/home/pages/actives/controllers/actives_controller.dart';
import 'package:iveco_find/src/modules/home/pages/actives/controllers/add_or_edit_active_controller.dart';
import 'package:iveco_find/src/modules/home/pages/actives/controllers/move_active_controller.dart';
import 'package:iveco_find/src/modules/home/pages/actives/controllers/write_off_active_controller.dart';
import 'package:iveco_find/src/modules/home/pages/inventory/controllers/inventories_controller.dart';
import 'package:iveco_find/src/modules/home/pages/inventory/controllers/inventory_details_controller.dart';
import 'package:iveco_find/src/modules/home/pages/supplier/controllers/add_or_edit_supplier_controller.dart';
import 'package:iveco_find/src/modules/home/pages/supplier/controllers/supplier_controller.dart';
import 'package:iveco_find/src/modules/home/pages/location/controllers/add_or_edit_location_controller.dart';
import 'package:iveco_find/src/modules/home/pages/location/controllers/add_or_edit_section_controller.dart';
import 'package:iveco_find/src/modules/home/pages/location/controllers/location_controller.dart';
import 'package:iveco_find/src/modules/home/pages/location/controllers/location_details_controller.dart';
import 'package:iveco_find/src/modules/home/pages/types/controllers/add_or_edit_type_controller.dart';
import 'package:iveco_find/src/modules/home/pages/types/controllers/types_controller.dart';
import 'package:iveco_find/src/modules/home/pages/user/controllers/add_or_edit_user_controller.dart';
import 'package:iveco_find/src/modules/home/pages/user/controllers/user_controller.dart';
import 'package:iveco_find/src/shared/repositories/active_repository.dart';
import 'package:iveco_find/src/shared/repositories/attachment_repository.dart';
import 'package:iveco_find/src/shared/services/attachment_opener/attachment_opener.dart';
import 'package:iveco_find/src/shared/services/attachment_cache/attachment_cache.dart';
import 'package:iveco_find/src/shared/services/attachment_compressor.dart';
import 'package:iveco_find/src/shared/repositories/auth_repository.dart';
import 'package:iveco_find/src/shared/repositories/category_repository.dart';
import 'package:iveco_find/src/shared/repositories/dashboard_repository.dart';
import 'package:iveco_find/src/shared/repositories/inventory_repository.dart';
import 'package:iveco_find/src/shared/repositories/location_repository.dart';
import 'package:iveco_find/src/shared/repositories/section_repository.dart';
import 'package:iveco_find/src/shared/repositories/supplier_repository.dart';
import 'package:iveco_find/src/shared/repositories/types_repository.dart';
import 'package:iveco_find/src/shared/repositories/user_repository.dart';

class Injections {
  /// [onSessionExpired]: chamado quando a renovação da sessão é recusada (ver [ClientDio]).
  static void inittialized({VoidCallback? onSessionExpired}) {
    //LOCALSTORAGE
    GetIt.instance.registerSingleton<LocalStorage>(LocalStorage());

    //IDIOMA
    GetIt.instance.registerSingleton<LocaleController>(
      LocaleController(storage: GetIt.instance.get<LocalStorage>()),
    );

    //DIO
    GetIt.instance.registerSingleton<ClientDio>(
      ClientDio(
        storage: GetIt.instance.get<LocalStorage>(),
        onSessionExpired: onSessionExpired,
      ),
    );

    //REPOSITORIES
    GetIt.instance.registerSingleton<AuthRepository>(
      AuthRepository(dio: GetIt.instance.get<ClientDio>()),
    );

    GetIt.instance.registerSingleton<TypesRepository>(
      TypesRepository(dio: GetIt.instance.get<ClientDio>()),
    );
    GetIt.instance.registerSingleton<SupplierRepository>(
      SupplierRepository(dio: GetIt.instance.get<ClientDio>()),
    );
    GetIt.instance.registerSingleton<LocationRepository>(
      LocationRepository(dio: GetIt.instance.get<ClientDio>()),
    );
    GetIt.instance.registerSingleton<SectionRepository>(
      SectionRepository(dio: GetIt.instance.get<ClientDio>()),
    );
    GetIt.instance.registerSingleton<CategoryRepository>(
      CategoryRepository(dio: GetIt.instance.get<ClientDio>()),
    );
    GetIt.instance.registerSingleton<ActiveRepository>(
      ActiveRepository(dio: GetIt.instance.get<ClientDio>()),
    );
    GetIt.instance.registerSingleton<AttachmentRepository>(
      AttachmentRepository(dio: GetIt.instance.get<ClientDio>()),
    );
    GetIt.instance.registerSingleton<UserRepository>(
      UserRepository(dio: GetIt.instance.get<ClientDio>()),
    );
    GetIt.instance.registerSingleton<DashboardRepository>(
      DashboardRepository(dio: GetIt.instance.get<ClientDio>()),
    );
    GetIt.instance.registerSingleton<InventoryRepository>(
      InventoryRepository(dio: GetIt.instance.get<ClientDio>()),
    );

    //CONTROLLER
    GetIt.instance.registerSingleton<AuthController>(
      AuthController(
        repository: GetIt.instance.get<AuthRepository>(),
        storage: GetIt.instance.get<LocalStorage>(),
      ),
    );

    GetIt.instance.registerSingleton<ChangePasswordController>(
      ChangePasswordController(
        repository: GetIt.instance.get<AuthRepository>(),
        storage: GetIt.instance.get<LocalStorage>(),
      ),
    );

    GetIt.instance.registerSingleton<HomeController>(
      HomeController(
        authRepository: GetIt.instance.get<AuthRepository>(),
        storage: GetIt.instance.get<LocalStorage>(),
      ),
    );

    GetIt.instance.registerSingleton<DashboardController>(
      DashboardController(
        repository: GetIt.instance.get<DashboardRepository>(),
      ),
    );

    GetIt.instance.registerSingleton<TypesController>(
      TypesController(typesRepository: GetIt.instance.get<TypesRepository>()),
    );
    GetIt.instance.registerSingleton<AddOrEditTypeController>(
      AddOrEditTypeController(
        repository: GetIt.instance.get<TypesRepository>(),
      ),
    );
    GetIt.instance.registerSingleton<SupplierController>(
      SupplierController(repository: GetIt.instance.get<SupplierRepository>()),
    );

    GetIt.instance.registerSingleton<AddOrEditSupplierController>(
      AddOrEditSupplierController(
        repository: GetIt.instance.get<SupplierRepository>(),
      ),
    );

    GetIt.instance.registerSingleton<LocationController>(
      LocationController(repository: GetIt.instance.get<LocationRepository>()),
    );
    GetIt.instance.registerSingleton<AddOrEditLocationController>(
      AddOrEditLocationController(
        repository: GetIt.instance.get<LocationRepository>(),
      ),
    );
    GetIt.instance.registerSingleton<LocationDetailsController>(
      LocationDetailsController(
        repository: GetIt.instance.get<SectionRepository>(),
      ),
    );
    GetIt.instance.registerSingleton<AddOrEditSectionController>(
      AddOrEditSectionController(
        repository: GetIt.instance.get<SectionRepository>(),
      ),
    );

    GetIt.instance.registerSingleton<ActivesController>(
      ActivesController(repository: GetIt.instance.get<ActiveRepository>()),
    );
    GetIt.instance.registerSingleton<AddOrEditActiveController>(
      AddOrEditActiveController(
        repository: GetIt.instance.get<ActiveRepository>(),
        typesRepository: GetIt.instance.get<TypesRepository>(),
        locationRepository: GetIt.instance.get<LocationRepository>(),
        sectionRepository: GetIt.instance.get<SectionRepository>(),
        supplierRepository: GetIt.instance.get<SupplierRepository>(),
      ),
    );
    GetIt.instance.registerSingleton<ActiveDetailsController>(
      ActiveDetailsController(
        repository: GetIt.instance.get<ActiveRepository>(),
        storage: GetIt.instance.get<LocalStorage>(),
        typesRepository: GetIt.instance.get<TypesRepository>(),
      ),
    );
    GetIt.instance.registerSingleton<ActiveAttachmentsController>(
      ActiveAttachmentsController(
        repository: GetIt.instance.get<AttachmentRepository>(),
        opener: PlatformAttachmentOpener(),
        compressor: const AttachmentCompressor(),
        cache: AttachmentCache.platform(),
      ),
    );
    GetIt.instance.registerSingleton<MoveActiveController>(
      MoveActiveController(
        repository: GetIt.instance.get<ActiveRepository>(),
        locationRepository: GetIt.instance.get<LocationRepository>(),
        sectionRepository: GetIt.instance.get<SectionRepository>(),
      ),
    );
    GetIt.instance.registerSingleton<WriteOffActiveController>(
      WriteOffActiveController(
        repository: GetIt.instance.get<ActiveRepository>(),
      ),
    );

    GetIt.instance.registerSingleton<InventoriesController>(
      InventoriesController(
        repository: GetIt.instance.get<InventoryRepository>(),
      ),
    );
    GetIt.instance.registerSingleton<InventoryDetailsController>(
      InventoryDetailsController(
        repository: GetIt.instance.get<InventoryRepository>(),
        activeRepository: GetIt.instance.get<ActiveRepository>(),
        locationRepository: GetIt.instance.get<LocationRepository>(),
        sectionRepository: GetIt.instance.get<SectionRepository>(),
      ),
    );

    GetIt.instance.registerSingleton<UserController>(
      UserController(repository: GetIt.instance.get<UserRepository>()),
    );
    GetIt.instance.registerSingleton<AddOrEditUserController>(
      AddOrEditUserController(repository: GetIt.instance.get<UserRepository>()),
    );
  }
}
