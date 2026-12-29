import 'package:flutter/material.dart';

import 'layout.dart';
import 'masonry_grid.dart';
import 'skeleton.dart';

/// Grade que monta poucos cards por vez e revela os próximos quando a rolagem
/// se aproxima do fim. Precisa estar dentro de uma área rolável.
class LazyMasonryGrid extends StatefulWidget {
  const LazyMasonryGrid(
      {required this.itemCount,
      required this.itemBuilder,
      this.hasMore = false,
      this.onLoadMore,
      this.loadMoreRequest = 0,
      this.resetKey,
      super.key});
  final int itemCount;
  final Widget Function(int index) itemBuilder;

  /// Há itens ainda não buscados no banco.
  final bool hasMore;
  final VoidCallback? onLoadMore;
  /// Incrementado pelo botão fixo para revelar a próxima página da grade.
  final int loadMoreRequest;

  /// Ao mudar (troca de filtro, por exemplo), volta a mostrar só os primeiros.
  final Object? resetKey;

  @override
  State<LazyMasonryGrid> createState() => _LazyMasonryGridState();
}

class _LazyMasonryGridState extends State<LazyMasonryGrid> {
  // Distância do fim, em pixels, em que os próximos começam a carregar.
  static const _threshold = 500.0;
  int _pageSize = 0;
  int _visible = 0;
  ScrollPosition? _position;
  bool _checkScheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _pageSize = gridPageSize(context);
    if (_visible < _pageSize) _visible = _pageSize;
    final position = Scrollable.of(context).position;
    if (position != _position) {
      _position?.removeListener(_scheduleCheck);
      _position = position..addListener(_scheduleCheck);
    }
  }

  @override
  void didUpdateWidget(covariant LazyMasonryGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resetKey != widget.resetKey) {
      _visible = _pageSize;
    } else if (oldWidget.loadMoreRequest != widget.loadMoreRequest) {
      _visible += _pageSize;
    }
  }

  @override
  void dispose() {
    _position?.removeListener(_scheduleCheck);
    super.dispose();
  }

  void _scheduleCheck() {
    if (_checkScheduled) return;
    _checkScheduled = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _checkScheduled = false;
        if (mounted) _check();
      })
      ..ensureVisualUpdate();
  }

  void _check() {
    final position = _position;
    if (position == null ||
        !position.hasContentDimensions ||
        position.extentAfter > _threshold) {
      return;
    }
    if (_visible < widget.itemCount) {
      setState(() => _visible += _pageSize);
    } else if (widget.hasMore) {
      widget.onLoadMore?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Também cobre telas altas, em que os primeiros cards não enchem a página.
    _scheduleCheck();
    final count = _visible < widget.itemCount ? _visible : widget.itemCount;
    final wide = isWideLayout(context);
    final columns = gridColumns(context);
    return MasonryGrid(
        columns: columns,
        columnSpacing: wide ? 20 : 12,
        itemSpacing: wide ? 20 : 14,
        children: [
          for (var i = 0; i < count; i++) widget.itemBuilder(i),
          if (widget.hasMore && count == widget.itemCount)
            for (var i = 0; i < columns; i++)
              ProductCardSkeleton(key: ValueKey('carregando-$i')),
        ]);
  }
}
