import 'package:flutter_test/flutter_test.dart';
import 'package:iveco_find/src/shared/enums/permission.dart';

void main() {
  // Mesma matriz de src/shared/permissoes.ts da API.
  Set<String> values(String? perfil) =>
      Permission.forProfile(perfil).map((e) => e.value).toSet();

  const base = {'conta:propria', 'ativos:ler', 'cadastros:ler'};
  const operacao = {
    ...base,
    'ativos:escrever',
    'ativos:movimentar',
    'inventario:executar',
  };

  test('ADMINISTRADOR tem todas as permissões', () {
    expect(values('ADMINISTRADOR'), {
      ...operacao,
      'ativos:baixar',
      'ativos:excluir',
      'cadastros:gerir',
      'usuarios:gerir',
      'inventario:encerrar',
    });
  });

  test('GESTOR = operação + baixar + encerrar inventário', () {
    expect(values('GESTOR'), {
      ...operacao,
      'ativos:baixar',
      'inventario:encerrar',
    });
  });

  test('só ADMINISTRADOR e GESTOR encerram/cancelam inventário', () {
    for (final perfil in ['ADMINISTRADOR', 'GESTOR']) {
      expect(values(perfil), contains('inventario:encerrar'), reason: perfil);
    }
    for (final perfil in ['OPERACIONAL', 'CONSULTA']) {
      expect(values(perfil), isNot(contains('inventario:encerrar')));
    }
    expect(values('CONSULTA'), isNot(contains('inventario:executar')));
  });

  test('OPERACIONAL = operação', () {
    expect(values('OPERACIONAL'), operacao);
  });

  test('CONSULTA só lê', () {
    expect(values('CONSULTA'), base);
  });

  test('perfil desconhecido ou ausente não tem permissão', () {
    expect(values(null), isEmpty);
    expect(values('OUTRO'), isEmpty);
  });
}
