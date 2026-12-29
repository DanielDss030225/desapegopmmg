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

/// Tira [before] de uma página pedida até ele, inclusive.
List<FeedEntry<T>> pageBefore<T>(
        FeedEntry<T>? before, List<FeedEntry<T>> page) =>
    before == null ? page : [...page.where((entry) => entry.id != before.id)];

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
    if (_disposed ||
        _loading ||
        (!_hasMore && !retry) ||
        (_error != null && !retry)) {
      return;
    }
    if (retry && _error != null) {
      _Page<T>? failedPage;
      for (final page in _pages) {
        if (page.failed) failedPage = page;
      }
      if (failedPage != null) {
        _loading = true;
        _error = null;
        _listenToPage(failedPage, retrying: true);
        notifyListeners();
        return;
      }
    }
    _loading = true;
    _error = null;
    final page = _Page<T>(pageSize, _oldest);
    _pages.add(page);
    _listenToPage(page);
    notifyListeners();
  }

  void _listenToPage(_Page<T> page, {bool retrying = false}) {
    page.failed = false;
    page.retrying = retrying;
    page.subscription = pageSource(page.before, page.limit).listen(
      (entries) => _onPage(page, entries),
      onError: (Object error) => _onError(page, error),
    );
  }

  void _onPage(_Page<T> page, List<FeedEntry<T>> entries) {
    if (_disposed) return;
    final ids = {for (final entry in entries) entry.id};
    final last = entries.isEmpty
        ? null
        : entries.reduce((a, b) => a.compareTo(b) < 0 ? a : b);
    final previous = page.entries;
    page.entries = entries;
    if (page.retrying) {
      page.retrying = false;
      _loading = false;
      _error = null;
    }

    if (previous != null) {
      for (final entry in previous.where((e) => !ids.contains(e.id))) {
        // Não remove de imediato: onValue pode entregar um snapshot
        // temporariamente incompleto durante a sincronização. O listener do
        // registro confirma se ele foi realmente excluído ou só ficou fora
        // deste recorte da página.
        _watchItem(entry.id);
      }
    }
    for (final entry in entries) {
      final current = _entries[entry.id];
      // O Realtime Database pode emitir um snapshot intermediário com a chave
      // do produto, mas sem o objeto completo (value == null). Não deixe esse
      // evento transitório apagar um anúncio já carregado do catálogo.
      if (entry.value == null && current?.value != null) {
        continue;
      }
      _entries[entry.id] = entry;
    }

    // onValue can emit more than once for a query (for example, first from
    // local state and then after synchronization). Derive pagination state
    // from every emission of the newest page. Otherwise an incomplete first
    // emission can leave hasMore=false forever, even after the full page
    // arrives. Keep the cursor fixed once a later page has been requested.
    if (_pages.isNotEmpty && identical(_pages.last, page)) {
      _loading = false;
      _error = null;
      _hasMore = entries.length >= page.limit;
      _oldest = last;
    }
    notifyListeners();
  }

  void _onError(_Page<T> page, Object error) {
    if (_disposed) return;
    page.subscription?.cancel();
    page.failed = true;
    _loading = false;
    _error = error;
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
  _Page(this.limit, this.before);
  final int limit;
  final FeedEntry<T>? before;
  StreamSubscription<List<FeedEntry<T>>>? subscription;
  bool failed = false;
  bool retrying = false;

  /// Nulo até a primeira resposta.
  List<FeedEntry<T>>? entries;
}
