import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:iveco_find/src/core/l10n/locale_controller.dart';
import 'package:iveco_find/src/core/pais/pais_model.dart';
import 'package:iveco_find/src/core/services/dio_client.dart';
import 'package:iveco_find/src/shared/utils/failure.dart';

/// Países em que o Usuário pode entrar (`GET /api/v1/paises`): rota global,
/// com sessão e sem `X-Pais`.
class PaisRepository {
  final ClientDio dio;
  PaisRepository({required this.dio});

  static const path = '/api/v1/paises';

  Future<Either<Failure, List<PaisModel>>> getPaises() async {
    try {
      final result = await dio.get<List<dynamic>>(
        path,
        isAuth: true,
        options: Options(extra: {ClientDio.withoutPaisKey: true}),
      );
      final data = result.data ?? const [];
      return Right(
        data
            .map((e) => PaisModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
    } catch (e) {
      return Left(_failure(e, L10n.current.paisFetchError));
    }
  }

  /// Lê o Problem Details da API (`detail`, `codigo`); sem ele, a mensagem padrão.
  Failure _failure(Object error, String fallback) {
    if (error is DioException && error.response?.data is Map) {
      final data = error.response!.data as Map;
      return Failure(
        message: data['detail'] as String? ?? fallback,
        code: data['codigo'] as String?,
      );
    }
    return Failure(message: fallback);
  }
}
