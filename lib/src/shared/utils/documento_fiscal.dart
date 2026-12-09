import 'package:flutter/services.dart';

/// Documento fiscal do Fornecedor pelo tipo do país (`PaisModel.documentoFiscal`,
/// vindo de `GET /paises`). Regra única para formulário, card e busca.
///
/// O app conhece só os tipos do contrato: `CNPJ` (alfanumérico, com dígitos
/// verificadores) e `CUIT` (regra da ARCA). Outro tipo: sem máscara e sem
/// validação local (a API valida).
class DocumentoFiscal {
  DocumentoFiscal._();

  static const cnpj = 'CNPJ';
  static const cuit = 'CUIT';

  /// Máscara por tipo: `0` é uma posição do documento.
  static const _masks = {cnpj: '00.000.000/0000-00', cuit: '00-00000000-0'};

  /// Máscara do tipo, ou `null` para tipo desconhecido.
  static String? mask(String tipo) => _masks[tipo];

  /// Tira a máscara (tudo que não é letra ou número) e passa para maiúsculas.
  static String normalize(String value) =>
      value.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toUpperCase();

  /// Valor da API (sem máscara) com a máscara do tipo. Sem máscara conhecida,
  /// ou com tamanho diferente do da máscara, devolve o valor como veio.
  static String format(String tipo, String value) {
    final pattern = mask(tipo);
    if (pattern == null) return value;
    final chars = normalize(value);
    if (chars.length != _slots(pattern)) return value;
    return _apply(pattern, chars);
  }

  /// Formatter de digitação do tipo, ou `null` para tipo desconhecido.
  static TextInputFormatter? inputFormatter(String tipo) {
    final pattern = mask(tipo);
    if (pattern == null) return null;
    return _MaskInputFormatter(pattern, allowLetters: tipo == cnpj);
  }

  /// `true` se o valor (com ou sem máscara) é válido para o tipo. Tipo
  /// desconhecido é sempre válido aqui.
  static bool isValid(String tipo, String value) {
    final doc = normalize(value);
    return switch (tipo) {
      cnpj => isValidCnpj(doc),
      cuit => isValidCuit(doc),
      _ => true,
    };
  }

  static const _cnpjDv1 = [5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
  static const _cnpjDv2 = [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];

  /// CNPJ já normalizado: 12 posições `[0-9A-Z]` + 2 dígitos verificadores;
  /// cada posição vale o código ASCII − 48. Caractere único repetido é inválido.
  static bool isValidCnpj(String doc) {
    if (!RegExp(r'^[0-9A-Z]{12}[0-9]{2}$').hasMatch(doc)) return false;
    if (RegExp(r'^(.)\1{13}$').hasMatch(doc)) return false;
    int dv(List<int> pesos) {
      var soma = 0;
      for (var i = 0; i < pesos.length; i++) {
        soma += (doc.codeUnitAt(i) - 48) * pesos[i];
      }
      final resto = soma % 11;
      return resto < 2 ? 0 : 11 - resto;
    }

    return dv(_cnpjDv1) == int.parse(doc[12]) &&
        dv(_cnpjDv2) == int.parse(doc[13]);
  }

  static const _cuitPrefixes = {'20', '23', '24', '27', '30', '33', '34'};
  static const _cuitPesos = [5, 4, 3, 2, 7, 6, 5, 4, 3, 2];

  /// CUIT já normalizado: 11 dígitos, prefixo aceito e dígito verificador
  /// `11 − (soma mod 11)`, com 11 → 0; resultado 10 é inválido.
  static bool isValidCuit(String doc) {
    if (!RegExp(r'^[0-9]{11}$').hasMatch(doc)) return false;
    if (!_cuitPrefixes.contains(doc.substring(0, 2))) return false;
    var soma = 0;
    for (var i = 0; i < _cuitPesos.length; i++) {
      soma += int.parse(doc[i]) * _cuitPesos[i];
    }
    var dv = 11 - (soma % 11);
    if (dv == 11) dv = 0;
    if (dv == 10) return false;
    return dv == int.parse(doc[10]);
  }

  static int _slots(String pattern) => '0'.allMatches(pattern).length;

  /// Aplica a máscara aos caracteres (pode estar incompleto, na digitação).
  static String _apply(String pattern, String chars) {
    final buffer = StringBuffer();
    var c = 0;
    for (var i = 0; i < pattern.length && c < chars.length; i++) {
      if (pattern[i] == '0') {
        buffer.write(chars[c++]);
      } else {
        buffer.write(pattern[i]);
      }
    }
    return buffer.toString();
  }
}

/// Máscara de digitação: separadores entram sozinhos; apagar um separador
/// apaga também o caractere anterior (backspace intuitivo).
class _MaskInputFormatter extends TextInputFormatter {
  final String pattern;
  final bool allowLetters;

  _MaskInputFormatter(this.pattern, {required this.allowLetters});

  String _clean(String value) {
    final normalized = DocumentoFiscal.normalize(value);
    return allowLetters
        ? normalized
        : normalized.replaceAll(RegExp(r'[^0-9]'), '');
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // Backspace de um caractere só (não colar/substituir o texto todo).
    final isDeleting = newValue.text.length == oldValue.text.length - 1;
    var chars = _clean(newValue.text);
    final oldChars = _clean(oldValue.text);
    if (isDeleting && chars.length == oldChars.length && chars.isNotEmpty) {
      chars = chars.substring(0, chars.length - 1);
    }
    final max = DocumentoFiscal._slots(pattern);
    if (chars.length > max) chars = chars.substring(0, max);
    final formatted = DocumentoFiscal._apply(pattern, chars);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
