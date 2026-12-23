import 'package:desapego_pmmg/masonry_grid.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<int> taps;

  Widget grid(List<double> heights) => MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 212,
                child: MasonryGrid(children: [
                  for (final (i, height) in heights.indexed)
                    GestureDetector(
                      key: ValueKey(i),
                      onTap: () => taps.add(i),
                      child: Container(height: height, color: Colors.grey),
                    ),
                ]),
              ),
            ),
          ),
        ),
      );

  setUp(() => taps = []);

  Rect rect(WidgetTester tester, int i) =>
      tester.getRect(find.byKey(ValueKey(i)));

  testWidgets('cada item entra na coluna mais curta, sem vazio',
      (tester) async {
    await tester.pumpWidget(grid([100, 300, 80, 50]));

    expect(rect(tester, 0), const Rect.fromLTWH(0, 0, 100, 100));
    expect(rect(tester, 1), const Rect.fromLTWH(112, 0, 100, 300));
    // Logo abaixo do item 0, e não abaixo do item mais alto da linha.
    expect(rect(tester, 2), const Rect.fromLTWH(0, 114, 100, 80));
    expect(rect(tester, 3), const Rect.fromLTWH(0, 208, 100, 50));
    expect(tester.getSize(find.byType(MasonryGrid)), const Size(212, 300));

    await tester.tap(find.byKey(const ValueKey(3)));
    expect(taps, [3]);
  });

  testWidgets('reorganiza quando a altura de um item muda', (tester) async {
    await tester.pumpWidget(grid([100, 300, 80]));
    expect(rect(tester, 2).left, 0);
    await tester.pumpWidget(grid([400, 300, 80]));
    expect(rect(tester, 2).topLeft, const Offset(112, 314));
  });

  testWidgets('itens de mesma altura seguem da esquerda para a direita',
      (tester) async {
    await tester.pumpWidget(grid([100, 100, 100, 100]));
    expect(rect(tester, 2).topLeft, const Offset(0, 114));
    expect(rect(tester, 3).topLeft, const Offset(112, 114));
  });
}
