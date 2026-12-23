import 'dart:async';

import 'package:desapego_pmmg/main.dart';
import 'package:desapego_pmmg/notifications.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

AppNotification note(String id, int createdAt,
        {String owner = 'lucas', bool free = false}) =>
    AppNotification(
        id: id,
        ownerId: owner,
        ownerName: 'Lucas Ferreira',
        productTitle: 'Item $id',
        isFree: free,
        createdAt: createdAt);

void main() {
  late StreamController<List<AppNotification>> source;
  late StreamController<int> seen;
  late List<int> saved;
  late List<String> alerts;
  late NotificationCenter center;

  setUp(() {
    source = StreamController(sync: true);
    seen = StreamController(sync: true);
    saved = [];
    alerts = [];
    center = NotificationCenter(
        userId: 'eu',
        notifications: source.stream,
        seenAt: seen.stream,
        saveSeenAt: (value) async => saved.add(value),
        onNew: (n) => alerts.add(n.id));
  });
  tearDown(() => center.dispose());

  test('avisa só sobre anúncios novos de outras pessoas', () {
    source.add([note('b', 20), note('c', 30)]);
    expect(alerts, isEmpty);
    source.add([note('b', 20), note('c', 30), note('d', 40)]);
    expect(alerts, ['d']);
    // Excluído o mais novo, um antigo volta à lista: não é novidade.
    source.add([note('a', 10), note('b', 20), note('c', 30)]);
    source.add([note('c', 30), note('meu', 50, owner: 'eu')]);
    expect(alerts, ['d']);
  });

  test('conta as não vistas e grava ao ver', () {
    source.add([note('a', 10), note('b', 20), note('meu', 30, owner: 'eu')]);
    expect(center.unread, 0, reason: 'ainda não sabe o que foi visto');
    seen.add(10);
    expect(center.unread, 1);
    center.markAllSeen();
    center.markAllSeen();
    expect((center.unread, saved.toString()), (0, '[30]'));
  });

  test('tempo decorrido', () {
    final now = DateTime(2026, 12, 23, 12);
    String ago(Duration d) =>
        timeAgo(now.subtract(d).millisecondsSinceEpoch, now);
    expect(ago(const Duration(seconds: 5)), 'agora');
    expect(ago(const Duration(minutes: 5)), 'há 5 min');
    expect(ago(const Duration(hours: 3)), 'há 3 h');
    expect(ago(const Duration(days: 2)), 'há 2 dias');
    expect(ago(const Duration(days: 20)), '03/12/2026');
  });

  testWidgets('sino e lista', (tester) async {
    final opened = <String>[];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
      appBar: AppBar(actions: [NotificationBell(center: center, onTap: () {})]),
      body: NotificationList(
          center: center,
          avatarBuilder: (_) => const CircleAvatar(),
          onOpen: (n) => opened.add(n.id),
          loading: const Text('carregando')),
    )));
    expect(find.text('carregando'), findsOneWidget);
    source.add([
      note('a', 10),
      note('b', 20, free: true),
      note('meu', 5, owner: 'eu')
    ]);
    seen.add(0);
    await tester.pump();
    await tester.pump();
    expect(
        find.text('Lucas Ferreira está vendendo: Item a', findRichText: true),
        findsOneWidget);
    expect(find.text('Lucas Ferreira está doando: Item b', findRichText: true),
        findsOneWidget);
    expect(find.text('Você está vendendo: Item meu', findRichText: true),
        findsOneWidget);
    expect(center.unread, 0);
    await tester.tap(find.textContaining('Item a', findRichText: true));
    expect(opened, ['a']);
  });

  testWidgets('aviso abre com o toque e some sozinho', (tester) async {
    var taps = 0, dismissed = 0;
    Widget app(String id) => MaterialApp(
            home: Scaffold(
          body: NotificationBanner(
              key: ValueKey(id),
              notification: note(id, 1),
              avatar: const CircleAvatar(),
              onTap: () => taps++,
              onDismissed: () => dismissed++),
        ));
    await tester.pumpWidget(app('a'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.textContaining('Lucas Ferreira', findRichText: true));
    expect((taps, dismissed), (1, 1));
    await tester.pumpWidget(app('b'));
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    expect((taps, dismissed), (1, 2));
  });

  testWidgets('perfil separa os vendidos', (tester) async {
    Product product(String id, {bool sold = false}) => Product(
        id: id,
        title: 'Item $id',
        category: 'Outros',
        price: 1,
        city: '',
        ownerId: 'eu',
        isSold: sold);
    var products = [product('a'), product('b', sold: true)];
    late StateSetter update;
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: StatefulBuilder(builder: (context, setState) {
        update = setState;
        return ListView(children: [
          MyAdsSection(
              products: products,
              cardBuilder: (p) => ProductCard(
                  key: ValueKey(p.id),
                  product: p,
                  onTap: () {},
                  onEdit: () {},
                  onMarkSold: () => update(() => products = [
                        for (final x in products)
                          product(x.id,
                              sold: x.id == p.id ? !p.isSold : x.isSold)
                      ]))),
        ]);
      }),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Item a'), findsOneWidget);
    expect(find.text('Item b'), findsNothing);
    await tester.ensureVisible(find.text('Marcar como vendido'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marcar como vendido'));
    await tester.pumpAndSettle();
    expect(find.text('Você não tem anúncios à venda.'), findsOneWidget);
    await tester.tap(find.text('Vendidos (2)'));
    await tester.pumpAndSettle();
    expect(find.text('Item a'), findsOneWidget);
    expect(find.text('VENDIDO'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
