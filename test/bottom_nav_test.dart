import 'package:desapego_pmmg/bottom_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('botões, arco e conteúdo atrás respondem ao toque',
      (tester) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final taps = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        extendBody: true,
        body: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => taps.add('conteúdo'),
            child: const SizedBox.expand()),
        bottomNavigationBar: AppBottomNav(
            catalogSelected: true,
            onCatalog: () => taps.add('catálogo'),
            onAnnounce: () => taps.add('anunciar'),
            onProfile: () => taps.add('perfil')),
      ),
    ));
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Catálogo'));
    await tester.tap(find.text('Perfil'));
    await tester.tap(find.byIcon(Icons.add));
    const arcTop = 600 - AppBottomNav.barHeight - AppBottomNav.bumpHeight;
    await tester.tapAt(const Offset(160, arcTop + 6)); // topo do arco
    await tester.tapAt(const Offset(30, arcTop + 6)); // ao lado do arco
    await tester.tapAt(const Offset(105, 590)); // barra, entre os botões
    expect(taps.take(5),
        ['catálogo', 'perfil', 'anunciar', 'anunciar', 'conteúdo']);
    expect(taps.skip(5), isNot(contains('conteúdo')));
  });

  testWidgets('visitante vê "Entrar" no lugar de "Perfil"', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        bottomNavigationBar: AppBottomNav(
            guest: true,
            catalogSelected: true,
            onCatalog: () {},
            onAnnounce: () {},
            onProfile: () => taps++),
      ),
    ));
    expect(find.text('Perfil'), findsNothing);
    await tester.tap(find.text('Entrar'));
    expect(taps, 1);
  });
}
