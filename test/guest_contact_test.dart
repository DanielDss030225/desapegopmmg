import 'package:desapego_pmmg/auth.dart';
import 'package:desapego_pmmg/guest_contact_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('só a mensagem do visitante leva a identificação', () {
    expect(contactMessage('Bicicleta'),
        'Olá! Tenho interesse no anúncio "Bicicleta".');
    expect(
        contactMessage('Bicicleta',
            guest: const GuestIdentity(name: 'Ana Souza', number: '123')),
        'Olá! Tenho interesse no anúncio "Bicicleta".\n\n'
        '*Nome:* Ana Souza\n*Número de polícia:* 123');
  });

  testWidgets('exige nome e número da lista e lembra na próxima vez',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    GuestIdentity? result;
    var offline = true;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result =
                await showModalBottomSheet<GuestIdentity>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => GuestContactSheet(
                        isListed: (number) async => offline
                            ? throw Exception('sem rede')
                            : number == '1000769')),
            child: const Text('conversar'),
          ),
        ),
      ),
    ));
    Future<void> tap(String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    Finder field(String label) => find.widgetWithText(TextField, label);

    await tap('conversar');
    await tap('Abrir conversa');
    expect(find.text('Informe seu nome.'), findsOneWidget);
    expect(find.text('Informe seu número de polícia.'), findsOneWidget);

    await tester.enterText(field('Nome'), '  Ana   Souza ');
    await tester.enterText(field('Número de polícia'), '999');
    await tap('Abrir conversa');
    expect(find.textContaining('Não foi possível conferir'), findsOneWidget);
    offline = false;
    await tap('Abrir conversa');
    expect(find.textContaining('não está na lista'), findsOneWidget);
    expect(result, isNull);

    await tester.enterText(field('Número de polícia'), '1000769');
    await tap('Abrir conversa');
    expect((result?.name, result?.number), ('Ana Souza', '1000769'));

    await tap('conversar');
    expect(find.text('Ana Souza'), findsOneWidget);
    expect(find.text('1000769'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
