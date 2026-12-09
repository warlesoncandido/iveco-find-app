import 'package:flutter/services.dart';
import 'package:iveco_find/src/shared/utils/helpers/money_helper.dart';

/// Digitação de valor em centavos (`1.234,50`), com o símbolo da moeda na frente.
class MoneyInputFormatter extends TextInputFormatter {
  MoneyInputFormatter({this.symbol = ''});

  /// Com o símbolo da moeda pelo código (`USD` → `US\$ 1.234,50`).
  MoneyInputFormatter.currency(String moeda)
    : symbol = '${MoneyHelper.symbol(moeda)} ';

  final String symbol;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    String digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');

    if (digits.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    final value = int.parse(digits);

    final cents = value % 100;
    final integer = value ~/ 100;

    final integerFormatted = _formatThousands(integer);

    final text = '$symbol$integerFormatted,${cents.toString().padLeft(2, '0')}';

    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  String _formatThousands(int value) {
    final str = value.toString();
    final buffer = StringBuffer();

    for (int i = 0; i < str.length; i++) {
      final position = str.length - i;

      buffer.write(str[i]);

      if (position > 1 && position % 3 == 1) {
        buffer.write('.');
      }
    }

    return buffer.toString();
  }
}
