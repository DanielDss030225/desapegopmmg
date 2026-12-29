import 'package:desapego_pmmg/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final ratio in [0.5, 0.75, 1.6]) {
    testWidgets('foto de proporção $ratio ocupa a largura do modal',
        (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: ProductDetailSheet(
              product: Product(
                  id: '1',
                  title: 'Teste',
                  category: 'Outros',
                  price: 26,
                  city: 'MG',
                  ownerId: '1',
                  ownerName: 'Anunciante',
                  imageAspectRatio: ratio),
            ),
          ),
        ),
      ));

      expect(tester.takeException(), isNull);
      final image = tester.getSize(find.byType(ProductImage));
      expect(image.width, 400);
      expect(image.height, closeTo(400 / ratio, .1));
      // Cantos retos só quando o modal ocupa toda a altura (800).
      final clip = find.byWidgetPredicate(
          (w) => w is ClipRRect && w.clipper is SheetClipper);
      final size = tester.getSize(clip);
      final rrect = tester.widget<ClipRRect>(clip).clipper!.getClip(size);
      expect(size.height, ratio == 1.6 ? lessThan(800) : 800);
      expect(rrect.tlRadiusX, ratio == 1.6 ? 28 : 0);
      expect(rrect.trRadiusX, ratio == 1.6 ? 28 : 0);
      // O botão de contato fica visível sem precisar rolar.
      expect(
          find.text('Conversar com anunciante').hitTestable(), findsOneWidget);
    });
  }

  testWidgets('anúncio sem preço e sem cidade', (tester) async {
    const product = Product(
        id: '1',
        title: 'Teste',
        category: 'Outros',
        price: 0,
        priceNegotiable: true,
        city: '',
        ownerId: '1');
    for (final widget in [
      const ProductDetailSheet(product: product),
      SingleChildScrollView(
          child: ProductCard(
              product: product,
              favorite: false,
              onTap: () {},
              onFavorite: () {})),
    ]) {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: widget)));
      expect(find.text('A combinar'), findsOneWidget);
      expect(find.byIcon(Icons.location_on_outlined), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('card do dono e modal mostram curtidas e visualizações',
      (tester) async {
    const product = Product(
        id: '1',
        title: 'Teste',
        category: 'Outros',
        price: 26,
        city: 'Belo Horizonte, MG',
        ownerId: '1',
        favoriteClicks: 1,
        viewsCount: 41);
    var edits = 0, taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: ProductCard(
              product: product, onTap: () => taps++, onEdit: () => edits++),
        ),
      ),
    ));
    for (final text in ['Teste', 'Belo Horizonte, MG', '1', '41']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(
        find.widgetWithIcon(IconButton, Icons.favorite_border), findsNothing);
    await tester.tap(find.byTooltip('Editar anúncio'));
    expect((edits, taps), (1, 0));

    // Visitante: sem coração nem lápis.
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: ProductCard(product: product, onTap: () {})))));
    expect(find.byType(IconButton), findsNothing);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: ProductCard(
                    product: product, onTap: () {}, onFavorite: () {})))));
    expect(
        find.widgetWithIcon(IconButton, Icons.favorite_border), findsOneWidget);

    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: ProductDetailSheet(product: product))));
    expect(find.text('1 curtida'), findsOneWidget);
    expect(find.text('42 visualizações'), findsOneWidget);
    // As barras seguem a mesma escala.
    await tester.pumpAndSettle();
    double bar(String label) => tester
        .widget<FractionallySizedBox>(find.byKey(ValueKey(label)))
        .widthFactor!;
    expect(bar('visualizações'), 1);
    expect(bar('curtida'), closeTo(1 / 42, .001));
    // Quem já entrou não vê o convite para fazer login.
    expect(find.text('Você é o dono deste anúncio?'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('visitante: convite ao dono do anúncio leva à entrada',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var logins = 0;
    for (final (size, wide) in [
      (const Size(360, 1000), false),
      (const Size(1280, 860), true)
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: ProductDetailSheet(
                  product: const Product(
                      id: '1',
                      title: 'Sem acessos',
                      category: 'Outros',
                      price: 0,
                      city: '',
                      ownerId: 'u1'),
                  fullScreen: wide,
                  onOwnerLogin: () => logins++))));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Faça login para gerenciá-lo'));
      await tester.tap(find.text('Faça login para gerenciá-lo'));
      expect(tester.takeException(), isNull);
    }
    expect(logins, 2);
  });
}
