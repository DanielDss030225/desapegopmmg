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

  double height(WidgetTester tester) =>
      tester.getSize(find.byType(AppHeader)).height;

  testWidgets('lupa abre a pesquisa aos poucos e já com foco', (tester) async {
    await pump(tester);
    expect(height(tester), 60);

    await tester.tap(find.byTooltip('Pesquisar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final halfway = height(tester);
    await tester.pumpAndSettle();
    expect(halfway, greaterThan(60));
    expect(halfway, lessThan(height(tester)));
    expect(opened, 1);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.enterText(find.byType(TextField), 'palio');
    expect(searches, ['palio']);

    await tester.tap(find.byTooltip('Fechar pesquisa'));
    await tester.pumpAndSettle();
    expect(height(tester), 60);
    expect(searches, ['palio', '']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('logo volta ao início e fecha a pesquisa', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('Pesquisar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'moto');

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

    await tester.tap(find.byTooltip('Pesquisar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'moto');
    state.close();
    await tester.pumpAndSettle();
    expect(searches, ['moto', '']);
    expect(height(tester), 60);
  });
}
