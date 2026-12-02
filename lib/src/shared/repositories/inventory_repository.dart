import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:iveco_find/src/core/l10n/locale_controller.dart';
import 'package:iveco_find/src/core/services/dio_client.dart';
import 'package:iveco_find/src/shared/enums/inventory_status.dart';
import 'package:iveco_find/src/shared/models/inventory_item_model.dart';
import 'package:iveco_find/src/shared/models/inventory_summary_model.dart';
import 'package:iveco_find/src/shared/models/pagination_model.dart';
import 'package:iveco_find/src/shared/utils/failure.dart';

/// Inventário por Localidade (`/api/v1/inventarios`).
class InventoryRepository {
  final ClientDio dio;
  InventoryRepository({required this.dio});

  static const alreadyOpen = 'INVENTARIO_JA_ABERTO';
  static const closed = 'INVENTARIO_ENCERRADO';
  static const unavailableActive = 'ATIVO_INDISPONIVEL_INVENTARIO';

  Future<Either<Failure, PaginationModel>> getInventories({
    required int page,
    String? locationId,
    InventoryStatus? status,
  }) async {
    try {
      final result = await dio.get(
        '/api/v1/inventarios',
        isAuth: true,
        queryParameters: {
          'pagina': page,
          'tamanhoPagina': 25,
          if (locationId != null) 'localidadeId': locationId,
          if (status != null) 'status': status.value,
        },
      );
      return Right(
        PaginationModel.fromJson(
          result.data,
          list: result.data['itens']
              .map<InventorySummaryModel>(
                (e) => InventorySummaryModel.fromJson(e),
              )
              .toList(),
        ),
      );
    } catch (e) {
      return Left(_failure(e, L10n.current.inventoriesFetchError));
    }
  }

  Future<Either<Failure, InventorySummaryModel>> openInventory(
    String locationId,
  ) async {
    try {
      final result = await dio.post(
        '/api/v1/inventarios',
        isAuth: true,
        data: {'localidadeId': locationId},
      );
      return Right(InventorySummaryModel.fromJson(result.data));
    } catch (e) {
      return Left(_failure(e, L10n.current.inventoryOpenError));
    }
  }

  Future<Either<Failure, InventorySummaryModel>> getInventory(String id) async {
    try {
      final result = await dio.get('/api/v1/inventarios/$id', isAuth: true);
      return Right(InventorySummaryModel.fromJson(result.data));
    } catch (e) {
      return Left(_failure(e, L10n.current.inventoryFetchError));
    }
  }

  Future<Either<Failure, List<InventoryItemModel>>> getItems(String id) async {
    try {
      final result = await dio.get(
        '/api/v1/inventarios/$id/itens',
        isAuth: true,
      );
      return Right(
        (result.data as List)
            .map((e) => InventoryItemModel.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
    } catch (e) {
      return Left(_failure(e, L10n.current.inventoryFetchError));
    }
  }

  /// Marca o Ativo como encontrado (fora da lista: entra como fora do lugar).
  Future<Either<Failure, InventoryItemModel>> markFound(
    String id,
    String activeId,
  ) async {
    try {
      final result = await dio.put(
        '/api/v1/inventarios/$id/itens/$activeId/encontrado',
        isAuth: true,
      );
      return Right(InventoryItemModel.fromJson(result.data));
    } catch (e) {
      return Left(_failure(e, L10n.current.inventoryMarkError));
    }
  }

  Future<Either<Failure, bool>> unmarkFound(String id, String activeId) async {
    try {
      await dio.delete(
        '/api/v1/inventarios/$id/itens/$activeId/encontrado',
        isAuth: true,
      );
      return const Right(true);
    } catch (e) {
      return Left(_failure(e, L10n.current.inventoryMarkError));
    }
  }

  Future<Either<Failure, InventorySummaryModel>> close(String id) async {
    try {
      final result = await dio.post(
        '/api/v1/inventarios/$id/encerrar',
        isAuth: true,
      );
      return Right(InventorySummaryModel.fromJson(result.data));
    } catch (e) {
      return Left(_failure(e, L10n.current.inventoryCloseError));
    }
  }

  Future<Either<Failure, InventorySummaryModel>> cancel(String id) async {
    try {
      final result = await dio.post(
        '/api/v1/inventarios/$id/cancelar',
        isAuth: true,
      );
      return Right(InventorySummaryModel.fromJson(result.data));
    } catch (e) {
      return Left(_failure(e, L10n.current.inventoryCancelError));
    }
  }

  /// Lê o Problem Details da API (`detail` e `codigo`); os códigos do Inventário
  /// saem com a mensagem no idioma do app.
  Failure _failure(Object error, String fallback) {
    if (error is DioException && error.response?.data is Map) {
      final data = error.response!.data as Map;
      final code = data['codigo'] as String?;
      final l = L10n.current;
      final known = switch (code) {
        alreadyOpen => l.inventoryAlreadyOpen,
        closed => l.inventoryClosedError,
        unavailableActive => l.inventoryActiveUnavailable,
        _ => null,
      };
      return Failure(
        message: known ?? (data['detail'] as String?) ?? fallback,
        code: code,
      );
    }
    return Failure(message: fallback);
  }
}
