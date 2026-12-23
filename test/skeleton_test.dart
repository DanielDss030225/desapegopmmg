import 'package:desapego_pmmg/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// PNG transparente de 1x1.
const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==';

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: child));

Widget _image(String data) => _app(Center(
      child: SizedBox.square(
        dimension: 80,
        child: Base64Image(data: data, fallback: const Text('sem foto')),
      ),
    ));

void main() {
  testWidgets('grade e listas cabem em uma tela estreita', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app(const SingleChildScrollView(
      padding: EdgeInsets.all(16),
      child: Column(children: [
        ProductGridSkeleton(),
        ListSkeleton(),
        ListSkeleton(circle: true),
      ]),
    )));
    await tester.pump(const Duration(milliseconds: 500));

    expect(tester.takeException(), isNull);
    expect(find.byType(ProductCardSkeleton), findsNWidgets(6));
    final first = tester.getTopLeft(find.byType(ProductCardSkeleton).at(0));
    final second = tester.getTopLeft(find.byType(ProductCardSkeleton).at(1));
    expect(second.dy, first.dy);
  });

  testWidgets('imagem troca o skeleton pela foto e não pisca no rebuild',
      (tester) async {
    await tester.pumpWidget(_image(_png));
    expect(find.byType(SkeletonBox), findsOneWidget);
    expect(tester.getSize(find.byType(SkeletonBox)), const Size(80, 80));

    await tester.runAsync(() => precacheImage(
        tester.widget<Image>(find.byType(Image)).image,
        tester.element(find.byType(Image))));
    await tester.pump();
    expect(find.byType(SkeletonBox), findsNothing);

    await tester.pumpWidget(_image(_png));
    expect(find.byType(SkeletonBox), findsNothing);
  });

  testWidgets('imagem vazia ou inválida mostra a alternativa', (tester) async {
    for (final data in ['', '%%%']) {
      await tester.pumpWidget(_image(data));
      expect(find.text('sem foto'), findsOneWidget);
    }
  });

  testWidgets('fica parado quando o sistema reduz animações', (tester) async {
    await tester.pumpWidget(const MediaQuery(
      data: MediaQueryData(disableAnimations: true),
      child: Directionality(
          textDirection: TextDirection.ltr, child: SkeletonBox()),
    ));
    expect(tester.hasRunningAnimations, isFalse);
  });
}
