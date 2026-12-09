import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iveco_find/src/shared/repositories/active_repository.dart';

import '../user/fakes.dart';

void main() {
  test('422 ATIVO_DE_OUTRO_PAIS: a falha traz o país do Ativo', () async {
    final dio = FakeClientDio();
    final error = problemDetails(422, 'ATIVO_DE_OUTRO_PAIS', 'Outro país');
    (error.response!.data as Map)['pais'] = 'AR';
    dio.error = error;

    final result = await ActiveRepository(dio: dio).getActive('a1');
    final failure = result.fold((l) => l, (r) => fail('deveria falhar'));
    expect(failure.code, ActiveRepository.otherCountry);
    expect(failure.pais, 'AR');
    expect(dio.calls.single.path, '/api/v1/ativos/a1');
  });

  test('404 sem extensão pais: pais nulo', () async {
    final dio = FakeClientDio()
      ..error = problemDetails(404, 'ATIVO_NAO_ENCONTRADO', 'Não existe');
    final result = await ActiveRepository(dio: dio).getActive('a1');
    final failure = result.fold((l) => l, (r) => fail('deveria falhar'));
    expect(failure.code, ActiveRepository.notFound);
    expect(failure.pais, isNull);
    expect(dio.error, isA<DioException>());
  });
}
