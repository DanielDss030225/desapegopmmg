import 'dart:ui' show PointerDeviceKind;

import 'package:desapego_pmmg/main.dart';
import 'package:desapego_pmmg/product_images.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Finder _position(int index, int count) => find.byWidgetPredicate(
    (w) => w is Semantics && w.properties.label == 'Foto $index de $count');

void main() {
  late int loads, taps;

  Widget carousel(
          {bool adaptHeight = false, bool fail = false, bool arrows = false}) =>
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 200,
              child: InkWell(
                onTap: () => taps++,
                child: PhotoCarousel(
                  cover: ProductPhoto('', 2),
                  count: 3,
                  adaptHeight: adaptHeight,
                  showArrows: arrows,
                  fallback: const ColoredBox(color: Colors.grey),
                  loadExtras: () async {
                    loads++;
                    if (fail && loads == 1) throw Exception('sem rede');
                    return [ProductPhoto('', 1), ProductPhoto('', .5)];
                  },
                ),
              ),
            ),
          ),
        ),
      );

  setUp(() => loads = taps = 0);

  Future<void> swipe(WidgetTester tester, double dx,
      {PointerDeviceKind kind = PointerDeviceKind.touch}) async {
    await tester.drag(find.byType(PageView), Offset(dx, 0), kind: kind);
    await tester.pumpAndSettle();
  }

  testWidgets('setas passam e voltam, sem parar nas pontas', (tester) async {
    await tester.pumpWidget(carousel(adaptHeight: true, arrows: true));
    await tester.pumpAndSettle();
    Future<void> press(String tooltip, int photo) async {
      await tester.tap(find.byTooltip(tooltip));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Foto $photo de 3'), findsOneWidget);
    }

    await press('Foto anterior', 3);
    await press('Próxima foto', 1);
    await press('Próxima foto', 2);
    await press('Próxima foto', 3);
    await press('Próxima foto', 1);
    expect(taps, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('setas só no modal e em telas largas', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const product = Product(
        id: '1',
        title: 'Teste',
        category: 'Outros',
        price: 1,
        city: '',
        ownerId: '1',
        imageCount: 3);
    Future<void> check(double width, Widget child, Matcher matcher) async {
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(body: SizedBox(width: 380, child: child))));
      expect(find.byTooltip('Próxima foto'), matcher);
      expect(find.byTooltip('Foto anterior'), matcher);
      await tester.pumpWidget(const SizedBox());
    }

    const modal = ProductImageFrame(product: product, adaptHeight: true);
    await check(1280, modal, findsOneWidget);
    await check(390, modal, findsNothing);
    await check(1280, const ProductImageFrame(product: product), findsNothing);
  });

  testWidgets('é infinito nos dois sentidos', (tester) async {
    await tester.pumpWidget(carousel());
    expect(_position(1, 3), findsOneWidget);

    for (final expected in [2, 3, 1, 2]) {
      await swipe(tester, -150);
      expect(_position(expected, 3), findsOneWidget);
    }
    for (final expected in [1, 3, 2, 1, 3]) {
      await swipe(tester, 150);
      expect(_position(expected, 3), findsOneWidget);
    }
  });

  testWidgets('só baixa as extras ao deslizar, e uma única vez',
      (tester) async {
    await tester.pumpWidget(carousel());
    await tester.pumpAndSettle();
    expect(loads, 0);
    await swipe(tester, -150);
    await swipe(tester, -150);
    expect(loads, 1);
  });

  testWidgets('arrasta com o mouse e mantém o toque no card', (tester) async {
    await tester.pumpWidget(carousel());
    await swipe(tester, -150, kind: PointerDeviceKind.mouse);
    expect(_position(2, 3), findsOneWidget);
    expect(taps, 0);
    await tester.tap(find.byType(PageView));
    expect(taps, 1);
  });

  testWidgets('altura: fixa no card, acompanha a foto no modal',
      (tester) async {
    await tester.pumpWidget(carousel());
    await swipe(tester, -150);
    expect(tester.getSize(find.byType(PhotoCarousel)), const Size(200, 100));

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(carousel(adaptHeight: true));
    await tester.pumpAndSettle();
    await swipe(tester, -150);
    expect(tester.getSize(find.byType(PhotoCarousel)), const Size(200, 200));
    await swipe(tester, -150);
    expect(tester.getSize(find.byType(PhotoCarousel)), const Size(200, 400));
  });

  testWidgets('permite tentar de novo se o download falhar', (tester) async {
    await tester.pumpWidget(carousel(fail: true));
    await swipe(tester, -150);
    await tester.tap(find.byTooltip('Carregar foto novamente'));
    await tester.pumpAndSettle();
    expect(loads, 2);
    expect(find.byTooltip('Carregar foto novamente'), findsNothing);
  });

  testWidgets('formulário limita a 6 fotos, remove e troca a capa',
      (tester) async {
    final photos = [for (var i = 0; i < 5; i++) ProductPhoto('', 1)];
    final second = photos[1];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(
          builder: (_, setState) => PhotoPickerGrid(
            photos: photos,
            onAdd: () => setState(() => photos.add(ProductPhoto('', 1))),
            onRemove: (p) => setState(() => photos.remove(p)),
            onMove: (p, index) => setState(() => photos
              ..remove(p)
              ..insert(index, p)),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('Adicionar'));
    await tester.pump();
    expect(photos, hasLength(6));
    expect(find.text('Adicionar'), findsNothing);

    await tester.tap(find.byKey(ObjectKey(second)));
    await tester.pump();
    expect(photos.first, second);
    expect(find.text('Capa'), findsOneWidget);

    await tester.tap(find.byTooltip('Remover foto').first);
    await tester.pump();
    expect(photos, isNot(contains(second)));
    expect(find.text('Adicionar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.windows]) {
    testWidgets('arrastar muda a ordem e a capa em ${platform.name}',
        (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      final photos = [for (var i = 0; i < 5; i++) ProductPhoto('', 1)];
      final [a, b, c, d, e] = photos.toList();
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: StatefulBuilder(
              builder: (_, setState) => PhotoPickerGrid(
                photos: photos,
                onAdd: () {},
                onRemove: (_) {},
                onMove: (p, index) => setState(() => photos
                  ..remove(p)
                  ..insert(index, p)),
              ),
            ),
          ),
        ),
      ));

      Future<void> drag(ProductPhoto from, ProductPhoto to) async {
        final target = tester.getCenter(find.byKey(ObjectKey(to)));
        final gesture = await tester
            .startGesture(tester.getCenter(find.byKey(ObjectKey(from))));
        await tester.pump(const Duration(milliseconds: 300));
        final start = tester.getCenter(find.byKey(ObjectKey(from)));
        for (var i = 1; i <= 10; i++) {
          await gesture.moveTo(Offset.lerp(start, target, i / 10)!);
          await tester.pump(const Duration(milliseconds: 16));
        }
        await gesture.up();
        await tester.pumpAndSettle();
      }

      await drag(c, a); // vira capa
      expect(photos, [c, a, b, d, e]);
      expect(
          find.descendant(
              of: find.byKey(ObjectKey(c)), matching: find.text('Capa')),
          findsOneWidget);
      await drag(c, b); // capa vai para a terceira posição
      expect(photos, [a, b, c, d, e]);
      await drag(e, b); // da segunda linha para a primeira
      expect(photos, [a, e, b, c, d]);
      expect(tester.takeException(), isNull);
      debugDefaultTargetPlatformOverride = null;
    });
  }
}
