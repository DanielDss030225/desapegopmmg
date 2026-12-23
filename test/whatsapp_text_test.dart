import 'package:desapego_pmmg/main.dart';
import 'package:desapego_pmmg/whatsapp_text.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Representa cada trecho como "texto" seguido de b, i, s ou m.
List<String> _parse(String text) =>
    whatsAppSpans(text, const TextStyle()).map((span) {
      final style = span.style!;
      return [
        span.text,
        '|',
        if (style.fontWeight == FontWeight.w700) 'b',
        if (style.fontStyle == FontStyle.italic) 'i',
        if (style.decoration == TextDecoration.lineThrough) 's',
        if (style.fontFamily == 'monospace') 'm',
      ].join();
    }).toList();

void main() {
  test('aplica os marcadores do WhatsApp', () {
    expect(_parse('*Palio* _2008_ ~30 mil~ `ok`'),
        ['Palio|b', ' |', '2008|i', ' |', '30 mil|s', ' |', 'ok|m']);
    expect(_parse('🚗 *À venda!*'), ['🚗 |', 'À venda!|b']);
  });

  test('combina marcadores', () {
    expect(_parse('*_novo_*'), ['novo|bi']);
    expect(_parse('*muito _novo_*'), ['muito |b', 'novo|bi']);
  });

  test('mantém como texto o que o WhatsApp não formata', () {
    for (final text in [
      '2 * 3 * 4',
      'nome_do_arquivo',
      '*sem fechar',
      '* espaço *',
      '**',
    ]) {
      expect(_parse(text), ['$text|']);
    }
  });

  testWidgets('modal mostra a descrição formatada', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: ProductDetailSheet(
          product: Product(
              id: '1',
              title: 'Teste',
              category: 'Outros',
              price: 26,
              city: 'MG',
              ownerId: '1',
              description: '*FIAT PALIO*\n\n- Completo\n1. Revisado\n'
                  '> Só venda\n```\ncódigo\n```\nfim'),
        ),
      ),
    ));

    expect(tester.takeException(), isNull);
    for (final text in [
      'FIAT PALIO',
      '•',
      'Completo',
      '1.',
      'Revisado',
      'Só venda',
      'código',
      'fim',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });

  List<String> links(String text) {
    final uris = <String>[];
    whatsAppSpans(text, const TextStyle(), recognizer: (uri) {
      uris.add('$uri');
      return TapGestureRecognizer();
    });
    return uris;
  }

  test('reconhece links completos, com www e só com o domínio', () {
    expect(links('Acesse https://www.agenda.viewgo.com.br/'),
        ['https://www.agenda.viewgo.com.br/']);
    const store =
        'https://play.google.com/store/apps/details?id=viewgo.ag.bizu.com&hl=pt_BR';
    expect(links(store), [store]);
    expect(links('www.pmmg.mg.gov.br e viewgo.com.br/app'),
        ['https://www.pmmg.mg.gov.br', 'https://viewgo.com.br/app']);
    expect(links('https://a.com/_x_/b'), ['https://a.com/_x_/b']);
  });

  test('deixa a pontuação e os marcadores fora do link', () {
    expect(links('Veja (https://a.com/b), ou https://c.com.'),
        ['https://a.com/b', 'https://c.com']);
    expect(links('*https://a.com/b*'), ['https://a.com/b']);
  });

  test('não cria link em e-mail, preço ou texto comum', () {
    for (final text in [
      'joao.silva@gmail.com',
      'maria.com.br@gmail.com',
      'R\$ 18.000',
      'Completo.Revisado',
      'fim.comecou',
      'https://',
    ]) {
      expect(links(text), isEmpty, reason: text);
    }
  });

  testWidgets('tocar no link abre o endereço', (tester) async {
    final opened = <Uri>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: WhatsAppText('Acesse:\nhttps://a.com/b',
            style: const TextStyle(), onLink: opened.add),
      ),
    ));
    await tester.tap(find.text('Acesse:'));
    expect(opened, isEmpty);
    await tester.tapAt(
        tester.getTopLeft(find.text('https://a.com/b')) + const Offset(20, 5));
    expect(opened, [Uri.parse('https://a.com/b')]);
  });

  test('transforma telefones brasileiros em link do WhatsApp', () {
    expect(links('📲 (48) 99189-4077'), ['https://wa.me/5548991894077']);
    expect(links('Chame +55 (48) 99189-4077!'),
        ['https://wa.me/5548991894077']);
    expect(links('Fixo: (31) 3333-4444 e cel 31 9 8888-7777.'), [
      'https://wa.me/553133334444',
      'https://wa.me/5531988887777',
    ]);
    expect(links('48991894077'), ['https://wa.me/5548991894077']);
    expect(links('5548991894077'), ['https://wa.me/5548991894077']);
  });

  test('não transforma CPF, data, preço ou código em link de telefone', () {
    for (final text in [
      'CPF 123.456.789-00',
      'Data 21/12/2026',
      'R\$ 1.236,36',
      'Código 12345678901234',
      '00 99189-4077',
      '20260101',
    ]) {
      expect(links(text), isEmpty, reason: text);
    }
  });

  testWidgets('tocar no telefone abre o WhatsApp daquele número',
      (tester) async {
    final opened = <Uri>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: WhatsAppText('Pode chamar ele:\n📲 (48) 99189-4077',
            style: const TextStyle(), onLink: opened.add),
      ),
    ));
    await tester.tapAt(
        tester.getTopLeft(find.text('📲 (48) 99189-4077')) +
            const Offset(90, 5));
    expect(opened, [Uri.parse('https://wa.me/5548991894077')]);
  });
}
