import 'package:intl/intl.dart';

/// Valores monetários pelo código da moeda (`BRL`, `ARS`, `USD`), sempre com
/// separadores `1.234,50`. Nunca converte nem soma moedas diferentes.
class MoneyHelper {
  MoneyHelper._();

  /// Moedas do contrato da API, na ordem do enum `moeda`.
  static const currencies = ['BRL', 'ARS', 'USD'];

  /// Símbolo da moeda; moeda fora do contrato aparece pelo próprio código.
  static String symbol(String moeda) => switch (moeda) {
    'BRL' => r'R$',
    'ARS' => r'$',
    'USD' => r'US$',
    _ => moeda,
  };

  /// Número com separadores `1.234,50`, sem símbolo.
  static String formatNumber(double value) =>
      NumberFormat('#,##0.00', 'pt_BR').format(value);

  /// Valor com o símbolo da moeda (`US$ 1.234,50`). Sem moeda: só o número.
  static String formatMoney(double value, String? moeda) {
    final number = formatNumber(value);
    if (moeda == null || moeda.isEmpty) return number;
    return '${symbol(moeda)} $number';
  }

  /// Decimal da API ("1234.50") com o símbolo da moeda.
  static String formatApiMoney(String value, String? moeda) =>
      formatMoney(double.parse(value), moeda);

  /// Texto do `MoneyInputFormatter` ("R$ 1.234,50") → decimal da API ("1234.50").
  static String? toApi(String value) {
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return null;
    final cents = int.parse(digits);
    return '${cents ~/ 100}.${(cents % 100).toString().padLeft(2, '0')}';
  }
}
