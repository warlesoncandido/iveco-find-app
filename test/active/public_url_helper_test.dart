import 'package:flutter_test/flutter_test.dart';
import 'package:iveco_find/src/shared/utils/helpers/public_url_helper.dart';

void main() {
  const id = '3f2b9c1e-0000-4000-8000-000000000001';

  test('usa PUBLIC_URL quando definida', () {
    expect(
      PublicUrl.ativo(
        id,
        publicUrl: 'https://find.exemplo.com',
        baseUrl: 'http://10.0.2.2:3000',
      ),
      'https://find.exemplo.com/a/$id',
    );
  });

  test('cai no BASE_URL quando PUBLIC_URL está vazia', () {
    expect(
      PublicUrl.ativo(id, publicUrl: '', baseUrl: 'http://localhost:3000'),
      'http://localhost:3000/a/$id',
    );
  });

  test('não gera barra dupla quando a origem termina em /', () {
    expect(
      PublicUrl.ativo(id, publicUrl: 'https://find.exemplo.com/', baseUrl: ''),
      'https://find.exemplo.com/a/$id',
    );
    expect(
      PublicUrl.ativo(id, publicUrl: '', baseUrl: 'http://localhost:3000//'),
      'http://localhost:3000/a/$id',
    );
  });

  group('idDoAtivo', () {
    test('lê o id da etiqueta', () {
      expect(PublicUrl.idDoAtivo('https://find.exemplo.com/a/$id'), id);
    });

    test('aceita outro host (etiqueta impressa com outro PUBLIC_URL)', () {
      expect(PublicUrl.idDoAtivo('http://10.0.2.2:3000/a/$id'), id);
      expect(PublicUrl.idDoAtivo('https://outro.host/app/a/$id'), id);
    });

    test('aceita barra final, query e espaços em volta', () {
      expect(PublicUrl.idDoAtivo('https://find.exemplo.com/a/$id/?x=1'), id);
      expect(PublicUrl.idDoAtivo('https://find.exemplo.com/a/$id?x=1#y'), id);
      expect(PublicUrl.idDoAtivo('  https://find.exemplo.com/a/$id\n'), id);
    });

    test('é o inverso de ativo()', () {
      final url = PublicUrl.ativo(id, publicUrl: 'https://find.exemplo.com');
      expect(PublicUrl.idDoAtivo(url), id);
    });

    test('URL sem /a/{id} não é etiqueta', () {
      expect(PublicUrl.idDoAtivo('https://outro.site'), isNull);
      expect(PublicUrl.idDoAtivo('https://outro.site/b/$id'), isNull);
      expect(PublicUrl.idDoAtivo('https://outro.site/a/'), isNull);
      expect(PublicUrl.idDoAtivo('https://outro.site/a/$id/extra'), isNull);
    });

    test('uuid malformado não é etiqueta', () {
      expect(PublicUrl.idDoAtivo('https://find.exemplo.com/a/123'), isNull);
      expect(
        PublicUrl.idDoAtivo('https://find.exemplo.com/a/3f2b9c1e-0000-4000-8000'),
        isNull,
      );
      expect(
        PublicUrl.idDoAtivo('https://find.exemplo.com/a/${id}x'),
        isNull,
      );
    });

    test('texto puro não é etiqueta', () {
      expect(PublicUrl.idDoAtivo('PAT-00123'), isNull);
      expect(PublicUrl.idDoAtivo('a/$id'), isNull);
      expect(PublicUrl.idDoAtivo(''), isNull);
    });
  });
}
