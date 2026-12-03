import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iveco_find/src/shared/components/i_pagination.dart';

void main() {
  late List<int> tapped;

  Future<void> pump(WidgetTester tester, int total, int current) async {
    tapped = [];
    tester.view.physicalSize = const Size(1200, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: IPagination(
            currentPage: current,
            totalPage: total,
            onTapPage: tapped.add,
          ),
        ),
      ),
    );
  }

  /// Rótulos visíveis entre as setas, na ordem.
  List<String> labels(WidgetTester tester) => tester
      .widgetList<Text>(
        find.descendant(
          of: find.byType(IPagination),
          matching: find.byType(Text),
        ),
      )
      .map((t) => t.data!)
      .toList();

  const cases = <(int, int, List<String>)>[
    (7, 1, ['1', '2', '3', '4', '5', '6', '7']),
    (8, 1, ['1', '2', '…', '8']),
    (8, 8, ['1', '…', '7', '8']),
    (80, 1, ['1', '2', '…', '80']),
    (80, 40, ['1', '…', '39', '40', '41', '…', '80']),
    (80, 80, ['1', '…', '79', '80']),
  ];

  for (final (total, current, expected) in cases) {
    testWidgets('total $total, página $current', (tester) async {
      await pump(tester, total, current);
      expect(tester.takeException(), isNull);
      expect(labels(tester), expected);
    });
  }

  testWidgets('tocar num número visível chama onTapPage com ele', (
    tester,
  ) async {
    await pump(tester, 80, 40);
    await tester.tap(find.text('41'));
    await tester.tap(find.text('80'));
    await tester.tap(find.text('1'));
    // A página atual não dispara.
    await tester.tap(find.text('40'));
    expect(tapped, [41, 80, 1]);
  });
}
