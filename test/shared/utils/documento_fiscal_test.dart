import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iveco_find/src/shared/utils/documento_fiscal.dart';

/// Digita [text] de uma vez no formatter, partindo do campo vazio.
String _type(TextInputFormatter formatter, String text) => formatter
    .formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: text))
    .text;

void main() {
  group('CNPJ', () {
    test('numérico e alfanumérico válidos', () {
      expect(DocumentoFiscal.isValid('CNPJ', '11.222.333/0001-81'), isTrue);
      expect(DocumentoFiscal.isValid('CNPJ', '11222333000181'), isTrue);
      expect(DocumentoFiscal.isValid('CNPJ', '12.ABC.345/01DE-35'), isTrue);
      expect(DocumentoFiscal.isValid('CNPJ', '12abc34501de35'), isTrue);
    });

    test('inválidos: DV errado, tamanho, repetido, letra no DV', () {
      expect(DocumentoFiscal.isValid('CNPJ', '12ABC34501DE36'), isFalse);
      expect(DocumentoFiscal.isValid('CNPJ', '11222333000182'), isFalse);
      expect(DocumentoFiscal.isValid('CNPJ', '1122233300018'), isFalse);
      expect(DocumentoFiscal.isValid('CNPJ', '00000000000000'), isFalse);
      expect(DocumentoFiscal.isValid('CNPJ', '12ABC34501DE3A'), isFalse);
    });

    test('máscara e formatter de digitação (aceita letras)', () {
      expect(
        DocumentoFiscal.format('CNPJ', '12ABC34501DE35'),
        '12.ABC.345/01DE-35',
      );
      final formatter = DocumentoFiscal.inputFormatter('CNPJ')!;
      expect(_type(formatter, '12abc34501de35999'), '12.ABC.345/01DE-35');
    });
  });

  group('CUIT', () {
    test('válidos', () {
      expect(DocumentoFiscal.isValid('CUIT', '20123456786'), isTrue);
      expect(DocumentoFiscal.isValid('CUIT', '20-12345678-6'), isTrue);
      expect(DocumentoFiscal.isValid('CUIT', '30500010912'), isTrue);
    });

    test('inválidos: DV errado, prefixo, tamanho, letras', () {
      expect(DocumentoFiscal.isValid('CUIT', '20123456787'), isFalse);
      // DV certo pela conta, mas prefixo 21 não existe.
      expect(DocumentoFiscal.isValid('CUIT', '21123456782'), isFalse);
      expect(DocumentoFiscal.isValid('CUIT', '2012345678'), isFalse);
      expect(DocumentoFiscal.isValid('CUIT', '2012345678A'), isFalse);
    });

    test('máscara e formatter de digitação (só dígitos)', () {
      expect(DocumentoFiscal.format('CUIT', '20123456786'), '20-12345678-6');
      final formatter = DocumentoFiscal.inputFormatter('CUIT')!;
      expect(_type(formatter, '20a1234567869'), '20-12345678-6');
      expect(_type(formatter, '201'), '20-1');
    });
  });

  test('tipo desconhecido: sem máscara nem validação local', () {
    expect(DocumentoFiscal.mask('RUT'), isNull);
    expect(DocumentoFiscal.inputFormatter('RUT'), isNull);
    expect(DocumentoFiscal.isValid('RUT', 'qualquer'), isTrue);
    expect(DocumentoFiscal.format('RUT', '12.345'), '12.345');
  });

  test('normalize tira a máscara e passa para maiúsculas', () {
    expect(DocumentoFiscal.normalize('12.abc.345/01de-35'), '12ABC34501DE35');
    expect(DocumentoFiscal.normalize('20-12345678-6'), '20123456786');
  });

  test('format devolve o valor como veio se o tamanho não bate', () {
    expect(DocumentoFiscal.format('CUIT', '123'), '123');
  });
}
