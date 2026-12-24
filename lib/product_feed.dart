import 'dart:async';

import 'package:flutter/foundation.dart';

const feedPageSize = 6;

class FeedEntry<T> implements Comparable<FeedEntry<T>> {
  const FeedEntry({required this.id, required this.createdAt, this.value});
  final String id;

  /// Nulo em registros antigos sem data, que o banco ordena por último.
  final num? createdAt;
  final T? value;

  @override
  int compareTo(FeedEntry<T> other) {
    final a = createdAt, b = other.createdAt;
    if (a == null && b != null) return -1;
    if (a != null && b == null) return 1;
    final byDate = a == null ? 0 : a.compareTo(b!);
    return byDate != 0 ? byDate : id.compareTo(other.id);
  }
}

/// Os [limit] registros mais recentes, anteriores a [before] se informado.
typedef FeedPageSource<T> = Stream<List<FeedEntry<T>>> Function(
    FeedEntry<T>? before, int limit);

/// Um único registro, ou nulo se ele não existir mais.
typedef FeedItemSource<T> = Stream<FeedEntry<T>?> Function(String id);

/// Carrega registros em páginas, do mais recente ao mais antigo, e mantém em
/// tempo real os que já foram carregados.
class ProductFeed<T> extends ChangeNotifier {
  ProductFeed(
      {required this.pageSource,
      required this.itemSource,
      this.pageSize = feedPageSize});
  final FeedPageSource<T> pageSource;
  final FeedItemSource<T> itemSource;

  /// Pode mudar entre uma busca e outra (tela redimensionada, por exemplo).
  int pageSize;

  final _entries = <String, FeedEntry<T>>{};
  final _pages = <_Page<T>>[];
  final _items = <String, StreamSubscription<FeedEntry<T>?>>{};
  FeedEntry<T>? _oldest;
  bool _disposed = false;

  bool get hasMore => _hasMore;
  bool _hasMore = true;
  bool get loading => _loading;
  bool _loading = false;
  Object? get error => _error;
  Object? _error;

  /// Ainda sem nenhuma resposta do banco.
  bool get firstLoad => _entries.isEmpty && _hasMore && _error == null;

  List<T> get values => [
        for (final entry
            in _entries.values.toList()..sort((a, b) => b.compareTo(a)))
          if (entry.value case final value?) value,
      ];

  /// Busca a próxima página. Depois de um erro, só repete com [retry].
  void loadMore({bool retry = false}) {
    if (_disposed || _loading || !_hasMore || (_error != null && !retry)) {
      return;
    }
    _loading = true;
    _error = null;
    final page = _Page<T>(pageSize);
    _pages.add(page);
    page.subscription = pageSource(_oldest, page.limit).listen(
      (entries) => _onPage(page, entries),
      onError: (Object error) => _onError(page, error),
    );
    notifyListeners();
  }

  void _onPage(_Page<T> page, List<FeedEntry<T>> entries) {
    if (_disposed) return;
    final ids = {for (final entry in entries) entry.id};
    final last = entries.isEmpty
        ? null
        : entries.reduce((a, b) => a.compareTo(b) < 0 ? a : b);
    final previous = page.entries;
    page.entries = entries;

    if (previous == null) {
      _loading = false;
    } else {
      for (final entry in previous.where((e) => !ids.contains(e.id))) {
        // Quem sai da página foi empurrado por um registro novo se for mais
        // antigo que todos os que ficaram; caso contrário, foi excluído.
        final pushedOut = entries.length >= page.limit &&
            last != null &&
            entry.compareTo(last) < 0;
        if (pushedOut) {
          _watchItem(entry.id);
        } else {
          _entries.remove(entry.id);
        }
      }
    }
    for (final entry in entries) {
      _entries[entry.id] = entry;
    }

    // onValue can emit more than once for a query (for example, first from
    // local state and then after synchronization). Derive pagination state
    // from every emission of the newest page. Otherwise an incomplete first
    // emission can leave hasMore=false forever, even after the full page
    // arrives. Keep the cursor fixed once a later page has been requested.
    if (_pages.isNotEmpty && identical(_pages.last, page)) {
      _hasMore = entries.length >= page.limit;
      _oldest = last;
    }
    notifyListeners();
  }

  void _onError(_Page<T> page, Object error) {
    if (_disposed) return;
    page.subscription?.cancel();
    if (page.entries == null) {
      _pages.remove(page);
      _loading = false;
      _error = error;
    }
    notifyListeners();
  }

  void _watchItem(String id) {
    final onOtherPage =
        _pages.any((page) => page.entries?.any((e) => e.id == id) ?? false);
    if (onOtherPage || _items.containsKey(id)) return;
    _items[id] = itemSource(id).listen((entry) {
      if (_disposed) return;
      if (entry == null) {
        _entries.remove(id);
      } else {
        _entries[id] = entry;
      }
      notifyListeners();
    }, onError: (Object _) {});
  }

  @override
  void dispose() {
    _disposed = true;
    for (final page in _pages) {
      page.subscription?.cancel();
    }
    for (final subscription in _items.values) {
      subscription.cancel();
    }
    super.dispose();
  }
}

class _Page<T> {
  _Page(this.limit);
  final int limit;
  StreamSubscription<List<FeedEntry<T>>>? subscription;

  /// Nulo até a primeira resposta.
  List<FeedEntry<T>>? entries;
}
