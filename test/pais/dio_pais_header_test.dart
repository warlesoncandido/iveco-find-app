import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iveco_find/src/core/pais/pais_repository.dart';
import 'package:iveco_find/src/core/services/dio_client.dart';

import '../user/fakes.dart';

/// Adapter falso: grava o `X-Pais` de cada requisição e responde por [handler].
class _Adapter implements HttpClientAdapter {
  _Adapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;
  final calls = <(String path, String? pais)>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.path, options.headers[ClientDio.paisHeader] as String?));
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(int status, Object body) => ResponseBody.fromString(
  json.encode(body),
  status,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

void main() {
  late FakeLocalStorage storage;
  late _Adapter adapter;
  String? pais;
  String validToken = 'old';

  ClientDio build() => ClientDio(
    storage: storage,
    baseUrl: 'http://api.test',
    httpClientAdapter: adapter,
    paisCode: () => pais,
  );

  setUp(() {
    pais = null;
    validToken = 'old';
    storage = FakeLocalStorage()
      ..values['auth'] = json.encode({
        'token': 'old',
        'refreshToken': 'r1',
        'trocaSenhaObrigatoria': false,
        'usuario': {
          'id': 'u1',
          'nome': 'Maria',
          'email': 'maria@iveco.com',
          'perfil': 'GESTOR',
        },
      });
    adapter = _Adapter((o) {
      if (o.path == ClientDio.refreshPath) {
        return _json(200, {'token': 'new', 'refreshToken': 'r2'});
      }
      if (o.path == PaisRepository.path) {
        return _json(200, [
          {
            'codigo': 'BR',
            'nome': 'Brasil',
            'moedaPadrao': 'BRL',
            'documentoFiscal': 'CNPJ',
          },
        ]);
      }
      if (o.headers['Authorization'] == 'Bearer $validToken') {
        return _json(200, {'ok': true});
      }
      return _json(401, {'status': 401, 'codigo': 'NAO_AUTENTICADO'});
    });
  });

  test('com país escolhido, toda requisição sai com X-Pais', () async {
    pais = 'AR';
    final client = build();
    await client.get<dynamic>('/api/v1/ativos', isAuth: true);
    await client.post<dynamic>('/api/v1/localidades', isAuth: true, data: {});
    await client.get<dynamic>('/api/v1/me', isAuth: true);
    expect(adapter.calls.map((c) => c.$2), ['AR', 'AR', 'AR']);
  });

  test('sem país escolhido, não manda X-Pais', () async {
    final client = build();
    await client.get<dynamic>('/api/v1/ativos', isAuth: true);
    expect(adapter.calls.single.$2, isNull);
  });

  test('a troca de país vale na próxima requisição', () async {
    pais = 'BR';
    final client = build();
    await client.get<dynamic>('/api/v1/ativos', isAuth: true);
    pais = 'AR';
    await client.get<dynamic>('/api/v1/ativos', isAuth: true);
    expect(adapter.calls.map((c) => c.$2), ['BR', 'AR']);
  });

  test('GET /paises vai com sessão e sem X-Pais', () async {
    pais = 'BR';
    final result = await PaisRepository(dio: build()).getPaises();
    expect(result.isRight(), isTrue);
    expect(result.getOrElse(() => []).single.nome, 'Brasil');
    expect(adapter.calls.single, (PaisRepository.path, null));
  });

  test('refresh e requisição refeita levam X-Pais', () async {
    pais = 'AR';
    validToken = 'new';
    final client = build();
    final r = await client.get<dynamic>('/api/v1/ativos', isAuth: true);
    expect(r.statusCode, 200);
    expect(adapter.calls, [
      ('/api/v1/ativos', 'AR'),
      (ClientDio.refreshPath, 'AR'),
      ('/api/v1/ativos', 'AR'),
    ]);
  });
}
