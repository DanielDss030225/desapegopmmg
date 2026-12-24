import 'package:desapego_pmmg/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('nome do anunciante: digitado, ou vindo do cadastro',
      (tester) async {
    final phone = TextEditingController(), name = TextEditingController();
    addTearDown(phone.dispose);
    addTearDown(name.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AdvertiserFields(
            phone: phone,
            name: name,
            lookup: (digits) async => switch (digits) {
                  '31999998888' => 'Sgt Ana Souza',
                  '31900000000' => throw Exception('sem rede'),
                  _ => null,
                }),
      ),
    ));
    final phoneField = find.byType(TextField).first;
    final nameField = find.byType(TextField).last;
    bool canEdit() => tester.widget<TextField>(nameField).enabled!;

    // Sem cadastro, ou sem resposta: vale o que o administrador digitar.
    await tester.enterText(nameField, 'Lucas Ferreira');
    for (final other in ['31988887777', '31900000000']) {
      await tester.enterText(phoneField, other);
      await tester.pump();
      expect((name.text, canEdit()), ('Lucas Ferreira', true));
    }

    await tester.enterText(phoneField, '31999998888');
    await tester.pump();
    expect((name.text, canEdit()), ('Sgt Ana Souza', false));

    // Ao trocar o telefone, o nome do outro cadastro não fica.
    await tester.enterText(phoneField, '31988887777');
    await tester.pump();
    expect((name.text, canEdit()), ('', true));
    expect(tester.takeException(), isNull);
  });
}
