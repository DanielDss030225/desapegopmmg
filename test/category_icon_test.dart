import 'package:desapego_pmmg/category_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

void main() {
  Future<bool> showsGun(WidgetTester tester, String key, String name) async {
    await tester
        .pumpWidget(MaterialApp(home: CategoryIcon(iconKey: key, name: name)));
    expect(tester.takeException(), isNull);
    return find.byType(FaIcon).evaluate().isNotEmpty;
  }

  testWidgets('Armamento usa o ícone de arma', (tester) async {
    expect(categoryIconLabels['gun'], 'Armamento');
    expect(await showsGun(tester, 'gun', 'Qualquer nome'), isTrue);
    // Categoria já cadastrada com o ícone genérico.
    expect(await showsGun(tester, 'category', 'Armamento'), isTrue);
  });

  testWidgets('as outras categorias não mudam', (tester) async {
    expect(await showsGun(tester, 'category', 'Outros'), isFalse);
    expect(await showsGun(tester, 'chair', 'Armamento'), isFalse);
  });

  testWidgets('cada opção tem um desenho próprio', (tester) async {
    expect(categoryIconLabels.length, 21);
    expect(categoryIconLabels['shoes'], 'Calçados');
    for (final key in categoryIconLabels.keys) {
      await tester.pumpWidget(MaterialApp(home: CategoryIcon(iconKey: key)));
      expect(find.byIcon(Icons.category_outlined),
          key == 'category' ? findsOneWidget : findsNothing,
          reason: key);
      expect(tester.takeException(), isNull);
    }
    // Já cadastrada com o ícone genérico.
    await tester.pumpWidget(const MaterialApp(
        home: CategoryIcon(iconKey: 'category', name: 'Calçados')));
    expect(find.byIcon(Icons.category_outlined), findsNothing);
  });
}
