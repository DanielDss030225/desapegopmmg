import 'package:desapego_pmmg/contact_phone.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reconhece o telefone com e sem o 9 e o 55', () {
    const all = {'31987654321', '3187654321', '5531987654321', '553187654321'};
    for (final phone in [
      '(31) 98765-4321',
      '3187654321',
      '+55 31 98765-4321'
    ]) {
      expect(phoneVariants(phone), all, reason: phone);
    }
    expect(phoneVariants('3133334444'), {'3133334444', '553133334444'});
    expect(phoneVariants('98765-4321'), isEmpty);
  });

  testWidgets('exige um telefone válido e avisa se não salvar', (tester) async {
    final saved = <String>[];
    var fail = true;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ContactPhoneGate(
          formatter: FilteringTextInputFormatter.digitsOnly,
          onSave: (phone) async {
            saved.add(phone);
            if (fail) throw Exception('sem internet');
          },
        ),
      ),
    ));
    await tester.tap(find.text('Salvar e continuar'));
    await tester.pump();
    expect(find.text('Informe o telefone com DDD.'), findsOneWidget);
    expect(saved, isEmpty);

    await tester.enterText(find.byType(TextField), '31987654321');
    await tester.tap(find.text('Salvar e continuar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Não foi possível salvar'), findsOneWidget);

    fail = false;
    await tester.tap(find.text('Salvar e continuar'));
    await tester.pumpAndSettle();
    expect(saved, ['31987654321', '31987654321']);
    expect(find.textContaining('Não foi possível salvar'), findsNothing);
  });
}
