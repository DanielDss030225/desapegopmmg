import 'package:desapego_pmmg/access_log.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('cada militar e cada IP tem a sua contagem', () {
    expect(accessKey(number: '100'), 'm_100');
    expect(accessKey(ip: '187.10.0.1'), 'v_187_10_0_1');
    expect(accessKey(ip: '2804:14c::1'), 'v_2804_14c__1');
    expect(accessKey(), 'v_desconhecido');
  });

  testWidgets('painel só mostra os acessos com a senha certa', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 1400);
    addTearDown(tester.view.reset);
    var extra = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(children: [
          AccessPanel(
              load: (password) async => password != '12345A'
                  ? null
                  : [
                      const AccessEntry(
                          count: 3, lastAt: 1000, ip: '187.10.0.1'),
                      AccessEntry(
                          count: 2 + extra,
                          lastAt: 2000,
                          name: 'Cel Fulano da Silva',
                          number: '100'),
                      for (var i = 0; i < 10; i++)
                        AccessEntry(count: 1, lastAt: i, ip: '10.0.0.$i'),
                    ]),
        ]),
      ),
    ));
    Future<void> open(String password) async {
      await tester.enterText(find.byType(TextField), password);
      await tester.tap(find.text('Ver acessos'));
      await tester.pumpAndSettle();
    }

    await open('99999Z');
    expect(find.text('Senha incorreta.'), findsOneWidget);
    expect(find.text('Total de acessos'), findsNothing);

    await open('12345A');
    expect(find.text('15'), findsOneWidget); // 3 + 2 + 10
    expect(find.text('Cel Fulano da Silva'), findsOneWidget);
    expect(find.textContaining('IP 187.10.0.1'), findsOneWidget);
    expect(find.text('3 acessos'), findsOneWidget);
    expect(find.byType(ListTile), findsNWidgets(10));
    // O acesso mais recente vem primeiro.
    expect(tester.getTopLeft(find.text('Cel Fulano da Silva')).dy,
        lessThan(tester.getTopLeft(find.textContaining('187.10.0.1')).dy));

    await tester.tap(find.text('Mostrar mais (2)'));
    await tester.pump();
    expect(find.byType(ListTile), findsNWidgets(12));

    extra = 1;
    await tester.tap(find.byTooltip('Atualizar acessos'));
    await tester.pumpAndSettle();
    expect(find.text('16'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
