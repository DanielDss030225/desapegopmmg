import 'package:desapego_pmmg/app_header.dart';
import 'package:desapego_pmmg/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<String> searches;
  late int home, opened;

  setUp(() {
    searches = [];
    home = opened = 0;
  });

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          AppHeader(
              logo: const Brand(size: 27),
              onLogoTap: () => home++,
              onSearchOpened: () => opened++,
              onSearch: searches.add),
        ]),
      ),
    ));
  }

  // A pesquisa só roda ao confirmar, com Enter ou com a lupa do campo.
  Future<void> search(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
  }

  double height(WidgetTester tester) =>
      tester.getSize(find.byType(AppHeader)).height;

  testWidgets('lupa abre a pesquisa aos poucos e já com foco', (tester) async {
    await pump(tester);
    expect(height(tester), 60);

    await tester.tap(find.byTooltip('Pesquisar').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final halfway = height(tester);
    await tester.pumpAndSettle();
    expect(halfway, greaterThan(60));
    expect(halfway, lessThan(height(tester)));
    expect(opened, 1);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.enterText(find.byType(TextField), 'palio');
    expect(searches, isEmpty);
    await tester.tap(find.byTooltip('Pesquisar'));
    await tester.pump();
    expect(searches, ['palio']);

    await tester.tap(find.byTooltip('Fechar pesquisa'));
    await tester.pumpAndSettle();
    expect(height(tester), 60);
    expect(searches, ['palio', '']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('logo volta ao início e fecha a pesquisa', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('Pesquisar').first);
    await tester.pumpAndSettle();
    await search(tester, 'moto');

    await tester.tap(find.byType(Brand));
    await tester.pumpAndSettle();
    expect(home, 1);
    expect(searches.last, '');
    expect(height(tester), 60);
  });

  testWidgets('pode ser fechada por fora, ao ir para o perfil', (tester) async {
    await pump(tester);
    final state = tester.state<AppHeaderState>(find.byType(AppHeader));
    state.close();
    expect(searches, isEmpty);

    await tester.tap(find.byTooltip('Pesquisar').first);
    await tester.pumpAndSettle();
    await search(tester, 'moto');
    state.close();
    await tester.pumpAndSettle();
    expect(searches, ['moto', '']);
    expect(height(tester), 60);
  });

  testWidgets('no computador, pesquisa e menu ficam sempre visíveis',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var profile = 0;
    Future<void> show(double width) async {
      tester.view.physicalSize = Size(width, 700);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Column(children: [
            AppHeader(
                wide: width >= 900,
                logo: const Brand(size: 27),
                onLogoTap: () => home++,
                onSearchOpened: () => opened++,
                onSearch: searches.add,
                actions: [
                  HeaderNavButton(
                      icon: const Icon(Icons.grid_view),
                      label: 'Catálogo',
                      selected: true,
                      onTap: () {}),
                  HeaderNavButton(
                      icon: const Icon(Icons.person),
                      label: 'Perfil',
                      onTap: () => profile++),
                ]),
          ]),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    await show(1400);
    await tester.pumpWidget(const SizedBox()); // fecha sem erro
    expect(tester.takeException(), isNull);

    await show(1400);
    final field = tester.getRect(find.byType(TextField));
    expect(field.left, greaterThan(tester.getRect(find.byType(Brand)).right));
    expect(field.right, lessThan(tester.getRect(find.text('Catálogo')).left));
    expect(find.byTooltip('Pesquisar'), findsOneWidget);
    await tester.tap(find.text('Perfil'));
    expect(profile, 1);

    await search(tester, 'moto');
    await tester.pump();
    expect(opened, 1);
    expect(searches, ['moto']);

    await show(900); // só ícones no menu
    expect(find.text('Perfil'), findsNothing);
    await tester.tap(find.byTooltip('Perfil'));
    expect(profile, 2);

    await show(400); // estreitar não esconde a pesquisa em andamento
    expect(find.text('moto'), findsOneWidget);
    expect(find.byTooltip('Fechar pesquisa'), findsOneWidget);

    await show(1400);
    await tester.tap(find.byTooltip('Limpar pesquisa'));
    expect(searches.last, '');
  });
}
