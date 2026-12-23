import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Grade em colunas independentes: cada item entra na coluna mais curta, sem
/// deixar o espaço vazio que haveria se as linhas fossem alinhadas.
class MasonryGrid extends MultiChildRenderObjectWidget {
  const MasonryGrid(
      {required super.children,
      this.columns = 2,
      this.columnSpacing = 12,
      this.itemSpacing = 14,
      super.key})
      : assert(columns > 0);
  final int columns;
  final double columnSpacing, itemSpacing;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMasonryGrid(columns, columnSpacing, itemSpacing);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderMasonryGrid)
          .configure(columns, columnSpacing, itemSpacing);
}

class _MasonryParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderMasonryGrid extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _MasonryParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _MasonryParentData> {
  _RenderMasonryGrid(this._columns, this._columnSpacing, this._itemSpacing);
  int _columns;
  double _columnSpacing, _itemSpacing;

  void configure(int columns, double columnSpacing, double itemSpacing) {
    if (columns == _columns &&
        columnSpacing == _columnSpacing &&
        itemSpacing == _itemSpacing) {
      return;
    }
    _columns = columns;
    _columnSpacing = columnSpacing;
    _itemSpacing = itemSpacing;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _MasonryParentData) {
      child.parentData = _MasonryParentData();
    }
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final columnWidth = (width - _columnSpacing * (_columns - 1)) / _columns;
    final childConstraints = BoxConstraints.tightFor(width: columnWidth);
    // Altura já ocupada em cada coluna, com o espaço para o próximo item.
    final heights = List<double>.filled(_columns, 0);

    var child = firstChild;
    while (child != null) {
      child.layout(childConstraints, parentUsesSize: true);
      var column = 0;
      for (var i = 1; i < _columns; i++) {
        // A tolerância mantém a ordem da esquerda para a direita nos empates.
        if (heights[i] < heights[column] - .5) column = i;
      }
      final data = child.parentData! as _MasonryParentData;
      data.offset =
          Offset(column * (columnWidth + _columnSpacing), heights[column]);
      // Itens vazios não ocupam nem o espaço entre os cards.
      if (child.size.height > 0) {
        heights[column] += child.size.height + _itemSpacing;
      }
      child = data.nextSibling;
    }

    final tallest = heights.reduce((a, b) => a > b ? a : b);
    size = constraints
        .constrain(Size(width, tallest > 0 ? tallest - _itemSpacing : 0));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
