import 'package:desapego_pmmg/city_field.dart';
import 'package:desapego_pmmg/municipios_mg.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('tem todos os municípios de MG, sem repetição', () {
    expect(municipiosMg.toSet().length, 853);
  });

  test('pesquisa ignora acentos, maiúsculas, hífens e apóstrofos', () {
    expect(searchCities('UBERLANDIA'), ['Uberlândia']);
    expect(searchCities('sao joao del'), ['São João del Rei']);
    expect(searchCities('olhos dagua'), ["Olhos-d'Água"]);
    expect(searchCities('guarda mor'), ['Guarda-Mor']);
    expect(searchCities('xyz'), isEmpty);
    expect(searchCities(' '), hasLength(853));
  });

  test('quem começa com o texto vem primeiro', () {
    final results = searchCities('para');
    final firstOther =
        results.indexWhere((c) => !c.toLowerCase().startsWith('par'));
    expect(firstOther, greaterThan(0));
    expect(
        results.skip(firstOther).any((c) => c.toLowerCase().startsWith('par')),
        isFalse);
  });

  testWidgets('abre, filtra ao digitar e seleciona', (tester) async {
    String? city;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(
          builder: (_, setState) => CityField(
              value: city, onChanged: (v) => setState(() => city = v)),
        ),
      ),
    ));

    await tester.tap(find.byType(CityField));
    await tester.pumpAndSettle();
    expect(find.text('Abadia dos Dourados'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'belo hor');
    await tester.pump();
    expect(find.text('Abadia dos Dourados'), findsNothing);
    await tester.tap(find.text('Belo Horizonte'));
    await tester.pumpAndSettle();

    expect(city, 'Belo Horizonte');
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Belo Horizonte'), findsOneWidget);
    await tester.tap(find.byTooltip('Limpar cidade'));
    await tester.pumpAndSettle();
    expect(city, isNull);
    expect(find.text('Belo Horizonte'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
