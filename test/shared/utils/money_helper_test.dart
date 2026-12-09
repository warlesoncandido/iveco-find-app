import 'package:flutter_test/flutter_test.dart';
import 'package:iveco_find/src/shared/utils/formatters/money_formatter.dart';
import 'package:iveco_find/src/shared/utils/helpers/money_helper.dart';

void main() {
  test('símbolo por moeda; outra moeda aparece pelo código', () {
    expect(MoneyHelper.symbol('BRL'), r'R$');
    expect(MoneyHelper.symbol('ARS'), r'$');
    expect(MoneyHelper.symbol('USD'), r'US$');
    expect(MoneyHelper.symbol('EUR'), 'EUR');
  });

  test('formatação com separadores 1.234,50 para todas as moedas', () {
    expect(MoneyHelper.formatApiMoney('1234.50', 'BRL'), r'R$ 1.234,50');
    expect(MoneyHelper.formatApiMoney('1234.50', 'ARS'), r'$ 1.234,50');
    expect(
      MoneyHelper.formatApiMoney('1234567.05', 'USD'),
      r'US$ 1.234.567,05',
    );
    expect(MoneyHelper.formatApiMoney('10.00', 'EUR'), 'EUR 10,00');
    expect(MoneyHelper.formatApiMoney('0.5', null), '0,50');
    expect(MoneyHelper.formatNumber(1234.5), '1.234,50');
  });

  test('toApi volta ao decimal da API, com qualquer símbolo', () {
    expect(MoneyHelper.toApi(r'US$ 1.234,50'), '1234.50');
    expect(MoneyHelper.toApi(r'$ 0,05'), '0.05');
    expect(MoneyHelper.toApi(''), isNull);
  });

  test('MoneyInputFormatter.currency usa o símbolo da moeda', () {
    final formatter = MoneyInputFormatter.currency('USD');
    final value = formatter.formatEditUpdate(
      TextEditingValue.empty,
      const TextEditingValue(text: '123450'),
    );
    expect(value.text, r'US$ 1.234,50');
  });
}
