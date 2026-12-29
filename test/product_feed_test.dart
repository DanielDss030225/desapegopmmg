import 'dart:async';

import 'package:desapego_pmmg/layout.dart';
import 'package:desapego_pmmg/lazy_masonry_grid.dart';
import 'package:desapego_pmmg/product_feed.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Imita as consultas do Realtime Database, inclusive as atualizações.
class _FakeDatabase {
  final rows = <String, FeedEntry<String>>{};
  final _changes = StreamController<void>.broadcast(sync: true);
  int pageRequests = 0;
  bool fail = false;

  void put(int n, {String? value, bool dated = true}) {
    final id = 'p${'$n'.padLeft(3, '0')}';
    rows[id] = FeedEntry(
        id: id, createdAt: dated ? n : null, value: value ?? 'item $n');
    _changes.add(null);
  }

  void delete(int n) {
    rows.remove('p${'$n'.padLeft(3, '0')}');
    _changes.add(null);
  }

  Stream<R> _watch<R>(R Function() read) async* {
    if (fail) throw Exception('sem rede');
    yield read();
    yield* _changes.stream.map((_) => read());
  }

  Stream<List<FeedEntry<String>>> page(FeedEntry<String>? before, int limit) {
    pageRequests++;
    return _watch(() {
      final list = rows.values
          .where((e) => before == null || e.compareTo(before) < 0)
          .toList()
        ..sort();
      return list.skip(list.length > limit ? list.length - limit : 0).toList();
    });
  }

  ProductFeed<String> feed() => ProductFeed<String>(
      pageSource: page, itemSource: (id) => _watch(() => rows[id]));
}

void main() {
  late _FakeDatabase db;
  late ProductFeed<String> feed;

  setUp(() {
    db = _FakeDatabase();
    for (var i = 1; i <= 15; i++) {
      db.put(i);
    }
    feed = db.feed();
  });

  Future<void> load() async {
    feed.loadMore();
    await pumpEventQueue();
  }

  List<String> items(int from, int to) =>
      [for (var i = from; i >= to; i--) 'item $i'];

  group('ProductFeed', () {
    tearDown(() => feed.dispose());

    test('busca de 6 em 6, do mais recente ao mais antigo', () async {
      await load();
      expect(feed.values, items(15, 10));
      expect(feed.hasMore, isTrue);
      await load();
      expect(feed.values, items(15, 4));
      await load();
      expect(feed.values, items(15, 1));
      expect(feed.hasMore, isFalse);
      await load();
      expect(db.pageRequests, 3);
    });

    test('não repete a busca enquanto uma está em andamento', () async {
      feed
        ..loadMore()
        ..loadMore();
      await pumpEventQueue();
      expect(db.pageRequests, 1);
    });

    test('anúncio novo entra no topo sem sumir com nenhum', () async {
      await load();
      await load();
      db.put(16);
      await pumpEventQueue();
      expect(feed.values, items(16, 4));
      // O que saiu da primeira página continua sendo atualizado.
      db.put(10, value: 'editado');
      await pumpEventQueue();
      expect(feed.values, contains('editado'));
      db.delete(10);
      await pumpEventQueue();
      expect(feed.values, isNot(contains('editado')));
      await load();
      expect(feed.values, [...items(16, 11), ...items(9, 1)]);
    });

    test('exclusão e edição aparecem na hora', () async {
      await load();
      await load();
      db.delete(12); // meio da página
      db.delete(10); // último da página
      db.put(5, value: 'editado');
      await pumpEventQueue();
      expect(feed.values, [
        'item 15',
        'item 14',
        'item 13',
        'item 11',
        ...items(9, 6),
        'editado',
        'item 4'
      ]);
      await load();
      expect(feed.values.toSet().length, 13);
      expect(feed.values.last, 'item 1');
    });

    test('anúncios sem data ficam por último e não se perdem', () async {
      db.rows.clear();
      for (var i = 1; i <= 8; i++) {
        db.put(i, dated: i > 7);
      }
      await load();
      await load();
      expect(feed.values, items(8, 1));
    });

    test('erro para a busca automática e permite tentar de novo', () async {
      db.fail = true;
      await load();
      expect(feed.error, isNotNull);
      await load();
      expect(db.pageRequests, 1);
      db.fail = false;
      feed.loadMore(retry: true);
      await pumpEventQueue();
      expect(feed.values, hasLength(6));
    });
  });

  group('LazyMasonryGrid', () {
    Future<void> pump(WidgetTester tester, bool Function(String) filter,
        {double itemHeight = 300}) async {
      tester.view.physicalSize = const Size(400, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      feed.loadMore();
      await tester.pumpWidget(MaterialApp(
        home: SingleChildScrollView(
          child: ListenableBuilder(
            listenable: feed,
            builder: (_, __) {
              final values = feed.values.where(filter).toList();
              return LazyMasonryGrid(
                itemCount: values.length,
                hasMore: feed.hasMore,
                onLoadMore: feed.loadMore,
                itemBuilder: (i) =>
                    SizedBox(height: itemHeight, child: Text(values[i])),
              );
            },
          ),
        ),
      ));
      // Sem pumpAndSettle: o skeleton anima enquanto houver mais itens.
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    Finder cards() => find.textContaining('item');

    testWidgets('carrega mais só ao se aproximar do fim', (tester) async {
      await pump(tester, (_) => true, itemHeight: 500);
      expect(cards(), findsNWidgets(6));
      expect(db.pageRequests, 1);

      await tester.drag(
          find.byType(SingleChildScrollView), const Offset(0, -900));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(cards(), findsNWidgets(12));
      expect(db.pageRequests, 2);
      await tester.pumpWidget(const SizedBox());
      feed.dispose();
    });

    testWidgets('filtro procura nas páginas seguintes', (tester) async {
      await pump(tester, (value) => value == 'item 1');
      expect(find.text('item 1'), findsOneWidget);
      expect(feed.hasMore, isFalse);
      await tester.pumpWidget(const SizedBox());
      feed.dispose();
    });
  });

  testWidgets('no computador: 4 colunas e páginas de 24', (tester) async {
    tester.view.physicalSize = const Size(1400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (var i = 16; i <= 60; i++) {
      db.put(i);
    }
    await tester.pumpWidget(MaterialApp(
      home: SingleChildScrollView(
        child: Builder(builder: (context) {
          feed
            ..pageSize = gridPageSize(context)
            ..loadMore();
          return ListenableBuilder(
            listenable: feed,
            builder: (_, __) => LazyMasonryGrid(
              itemCount: feed.values.length,
              hasMore: feed.hasMore,
              onLoadMore: feed.loadMore,
              itemBuilder: (i) =>
                  SizedBox(height: 400, child: Text(feed.values[i])),
            ),
          );
        }),
      ),
    ));
    Future<void> settle() async {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    await settle();
    expect(find.textContaining('item'), findsNWidgets(24));
    expect(db.pageRequests, 1);
    final top = tester.getTopLeft(find.text('item 60')).dy;
    for (final item in ['item 59', 'item 58', 'item 57']) {
      expect(tester.getTopLeft(find.text(item)).dy, top);
    }
    expect(tester.getTopLeft(find.text('item 56')).dy, greaterThan(top));

    await tester.drag(
        find.byType(SingleChildScrollView), const Offset(0, -1800));
    await settle();
    expect(find.textContaining('item'), findsNWidgets(48));
    expect(db.pageRequests, 2);
    await tester.pumpWidget(const SizedBox());
    feed.dispose();
  });

  test('página pedida até o cursor, inclusive, vem completa sem ele', () async {
    // Como o servidor responde: o cursor conta no limite.
    final all = [
      for (var i = 0; i < 20; i++) FeedEntry(id: 'p$i', createdAt: i, value: i)
    ];
    final feed = ProductFeed<int>(
        pageSource: (before, limit) {
          final upTo = [
            for (final e in all)
              if (before == null || e.compareTo(before) <= 0) e
          ];
          final size = before == null ? limit : limit + 1;
          final page =
              upTo.length > size ? upTo.sublist(upTo.length - size) : upTo;
          return Stream.value(pageBefore(before, page));
        },
        itemSource: (_) => const Stream.empty());
    final counts = <int>[];
    while (feed.hasMore) {
      feed.loadMore();
      await Future<void>.delayed(Duration.zero);
      counts.add(feed.values.length);
    }
    expect(counts, [6, 12, 18, 20]);
    feed.dispose();
  });

  testWidgets('categorias: centralizadas no computador, roláveis no celular',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> show(double width) async {
      tester.view.physicalSize = Size(width, 300);
      await tester.pumpWidget(MaterialApp(
        home: HorizontalStrip(
            itemCount: 8,
            itemBuilder: (i) => SizedBox(key: ValueKey(i), width: 70)),
      ));
      expect(tester.takeException(), isNull);
    }

    await show(1000);
    final left = tester.getRect(find.byKey(const ValueKey(0))).left;
    final right = tester.getRect(find.byKey(const ValueKey(7))).right;
    expect(left, closeTo(1000 - right, .1));
    expect(left, greaterThan(100));

    await show(400);
    expect(tester.getRect(find.byKey(const ValueKey(0))).left, 0);
    await tester.drag(find.byType(HorizontalStrip), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(const ValueKey(7))).right, 400);
  });

  testWidgets('categorias no celular: rolam até as bordas da tela',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 300);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: HorizontalStrip(
          edgePadding: 20,
          itemCount: 8,
          itemBuilder: (i) => SizedBox(key: ValueKey(i), width: 70)),
    ));
    Rect item(int i) => tester.getRect(find.byKey(ValueKey(i)));
    expect(tester.getRect(find.byType(SingleChildScrollView)).width, 400);
    expect(item(0).left, 20);
    await tester.drag(find.byType(HorizontalStrip), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(item(7).right, 380);
  });
}
