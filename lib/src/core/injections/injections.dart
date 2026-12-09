import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';
import 'package:iveco_find/src/core/l10n/locale_controller.dart';
import 'package:iveco_find/src/core/pais/pais_controller.dart';
import 'package:iveco_find/src/core/pais/pais_repository.dart';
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
  /// [storage] substitui o `LocalStorage` do aparelho e [attachmentCache], o
  /// cache de Anexos da plataforma (testes).
  static void inittialized({
    VoidCallback? onSessionExpired,
    @visibleForTesting LocalStorage? storage,
    @visibleForTesting AttachmentCache Function()? attachmentCache,
  }) {
    _newAttachmentCache = attachmentCache ?? AttachmentCache.platform;
    //LOCALSTORAGE
    GetIt.instance.registerSingleton<LocalStorage>(storage ?? LocalStorage());

    //IDIOMA
    GetIt.instance.registerSingleton<LocaleController>(
      LocaleController(storage: GetIt.instance.get<LocalStorage>()),
    );

    //DIO: toda requisição leva o `X-Pais` do país da sessão.
    GetIt.instance.registerSingleton<ClientDio>(
      ClientDio(
        storage: GetIt.instance.get<LocalStorage>(),
        onSessionExpired: onSessionExpired,
        paisCode: () => GetIt.instance.isRegistered<PaisController>()
            ? GetIt.instance.get<PaisController>().codigo
            : null,
      ),
    );

    //PAÍS (fora dos dados por país: sobrevive à troca)
    GetIt.instance.registerSingleton<PaisController>(
      PaisController(
        storage: GetIt.instance.get<LocalStorage>(),
        repository: PaisRepository(dio: GetIt.instance.get<ClientDio>()),
        onSwitch: resetCountryData,
      ),
    );

    _unregisters.clear();
    _registerData();
  }

  /// Desfaz o registro de cada singleton de dados (ver [_data]).
  static final _unregisters = <void Function()>[];

  static AttachmentCache? _attachmentCache;
  static AttachmentCache Function() _newAttachmentCache =
      AttachmentCache.platform;

  /// Singleton que guarda dado vindo da API (listas, detalhes, paginações,
  /// filtros, escolhas de formulário): recriado na troca de país.
  static void _data<T extends Object>(T instance) {
    GetIt.instance.registerSingleton<T>(instance);
    _unregisters.add(() {
      if (GetIt.instance.isRegistered<T>()) GetIt.instance.unregister<T>();
    });
  }

  /// Troca de país: descarta tudo que veio da API no país anterior (todos os
  /// singletons de dados e o cache de Anexos) e registra instâncias novas.
  /// Ficam `LocalStorage`, `LocaleController`, `ClientDio`, `PaisController`
  /// e a sessão salva.
  ///
  /// O cache antigo é apagado (e aguardado) antes de registrar o novo: os dois
  /// usam a mesma pasta, então limpar depois apagaria o que o novo gravasse.
  /// A troca de registros em si é síncrona (o GetIt nunca fica sem eles).
  static Future<void> resetCountryData() async {
    final cache = _attachmentCache;
    _attachmentCache = null;
    if (cache != null) await cache.clear();
    for (final unregister in _unregisters.reversed) {
      unregister();
    }
    _unregisters.clear();
    _registerData();
  }

  static void _registerData() {
    //REPOSITORIES
    _data<AuthRepository>(AuthRepository(dio: GetIt.instance.get<ClientDio>()));

    _data<TypesRepository>(
      TypesRepository(dio: GetIt.instance.get<ClientDio>()),
    );
    _data<SupplierRepository>(
      SupplierRepository(dio: GetIt.instance.get<ClientDio>()),
    );
    _data<LocationRepository>(
      LocationRepository(dio: GetIt.instance.get<ClientDio>()),
    );
    _data<SectionRepository>(
      SectionRepository(dio: GetIt.instance.get<ClientDio>()),
    );
    _data<CategoryRepository>(
      CategoryRepository(dio: GetIt.instance.get<ClientDio>()),
    );
    _data<ActiveRepository>(
      ActiveRepository(dio: GetIt.instance.get<ClientDio>()),
    );
    _data<AttachmentRepository>(
      AttachmentRepository(dio: GetIt.instance.get<ClientDio>()),
    );
    _data<UserRepository>(UserRepository(dio: GetIt.instance.get<ClientDio>()));
    _data<DashboardRepository>(
      DashboardRepository(dio: GetIt.instance.get<ClientDio>()),
    );
    _data<InventoryRepository>(
      InventoryRepository(dio: GetIt.instance.get<ClientDio>()),
    );

    //CONTROLLER
    _data<AuthController>(
      AuthController(
        repository: GetIt.instance.get<AuthRepository>(),
        storage: GetIt.instance.get<LocalStorage>(),
      ),
    );

    _data<ChangePasswordController>(
      ChangePasswordController(
        repository: GetIt.instance.get<AuthRepository>(),
        storage: GetIt.instance.get<LocalStorage>(),
      ),
    );

    _data<HomeController>(
      HomeController(
        authRepository: GetIt.instance.get<AuthRepository>(),
        storage: GetIt.instance.get<LocalStorage>(),
        paisController: GetIt.instance.get<PaisController>(),
      ),
    );

    _data<DashboardController>(
      DashboardController(
        repository: GetIt.instance.get<DashboardRepository>(),
      ),
    );

    _data<TypesController>(
      TypesController(typesRepository: GetIt.instance.get<TypesRepository>()),
    );
    _data<AddOrEditTypeController>(
      AddOrEditTypeController(
        repository: GetIt.instance.get<TypesRepository>(),
      ),
    );
    _data<SupplierController>(
      SupplierController(repository: GetIt.instance.get<SupplierRepository>()),
    );

    _data<AddOrEditSupplierController>(
      AddOrEditSupplierController(
        repository: GetIt.instance.get<SupplierRepository>(),
      ),
    );

    _data<LocationController>(
      LocationController(repository: GetIt.instance.get<LocationRepository>()),
    );
    _data<AddOrEditLocationController>(
      AddOrEditLocationController(
        repository: GetIt.instance.get<LocationRepository>(),
      ),
    );
    _data<LocationDetailsController>(
      LocationDetailsController(
        repository: GetIt.instance.get<SectionRepository>(),
      ),
    );
    _data<AddOrEditSectionController>(
      AddOrEditSectionController(
        repository: GetIt.instance.get<SectionRepository>(),
      ),
    );

    _data<ActivesController>(
      ActivesController(repository: GetIt.instance.get<ActiveRepository>()),
    );
    _data<AddOrEditActiveController>(
      AddOrEditActiveController(
        repository: GetIt.instance.get<ActiveRepository>(),
        typesRepository: GetIt.instance.get<TypesRepository>(),
        locationRepository: GetIt.instance.get<LocationRepository>(),
        sectionRepository: GetIt.instance.get<SectionRepository>(),
        supplierRepository: GetIt.instance.get<SupplierRepository>(),
      ),
    );
    _data<ActiveDetailsController>(
      ActiveDetailsController(
        repository: GetIt.instance.get<ActiveRepository>(),
        storage: GetIt.instance.get<LocalStorage>(),
        typesRepository: GetIt.instance.get<TypesRepository>(),
      ),
    );
    _data<ActiveAttachmentsController>(
      ActiveAttachmentsController(
        repository: GetIt.instance.get<AttachmentRepository>(),
        opener: PlatformAttachmentOpener(),
        compressor: const AttachmentCompressor(),
        cache: _attachmentCache = _newAttachmentCache(),
      ),
    );
    _data<MoveActiveController>(
      MoveActiveController(
        repository: GetIt.instance.get<ActiveRepository>(),
        locationRepository: GetIt.instance.get<LocationRepository>(),
        sectionRepository: GetIt.instance.get<SectionRepository>(),
      ),
    );
    _data<WriteOffActiveController>(
      WriteOffActiveController(
        repository: GetIt.instance.get<ActiveRepository>(),
      ),
    );

    _data<InventoriesController>(
      InventoriesController(
        repository: GetIt.instance.get<InventoryRepository>(),
      ),
    );
    _data<InventoryDetailsController>(
      InventoryDetailsController(
        repository: GetIt.instance.get<InventoryRepository>(),
        activeRepository: GetIt.instance.get<ActiveRepository>(),
        locationRepository: GetIt.instance.get<LocationRepository>(),
        sectionRepository: GetIt.instance.get<SectionRepository>(),
      ),
    );

    _data<UserController>(
      UserController(repository: GetIt.instance.get<UserRepository>()),
    );
    _data<AddOrEditUserController>(
      AddOrEditUserController(repository: GetIt.instance.get<UserRepository>()),
    );
  }
}
