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
}
