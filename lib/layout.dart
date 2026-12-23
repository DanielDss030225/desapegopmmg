import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// A partir desta largura, o app usa o layout de computador.
const wideBreakpoint = 900.0;
const _contentMaxWidth = 1280.0;

bool isWideLayout(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= wideBreakpoint;

int gridColumns(BuildContext context) => isWideLayout(context) ? 4 : 2;

/// Quantos anúncios são buscados e exibidos por vez.
int gridPageSize(BuildContext context) => isWideLayout(context) ? 24 : 6;

/// Margem lateral: [narrow] no celular; no computador, centraliza o conteúdo.
double sidePadding(BuildContext context, double narrow) => isWideLayout(context)
    ? math.max(24, (MediaQuery.sizeOf(context).width - _contentMaxWidth) / 2)
    : narrow;

/// Faixa horizontal que rola quando não cabe e, no computador, é centralizada.
class HorizontalStrip extends StatelessWidget {
  const HorizontalStrip(
      {required this.itemCount,
      required this.itemBuilder,
      this.spacing = 10,
      super.key});
  final int itemCount;
  final Widget Function(int index) itemBuilder;
  final double spacing;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) => ScrollConfiguration(
          // Permite arrastar com o mouse quando há muitos itens.
          behavior: ScrollConfiguration.of(context).copyWith(
              scrollbars: false, dragDevices: PointerDeviceKind.values.toSet()),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: constraints.maxWidth),
              child: Row(
                mainAxisAlignment: isWideLayout(context)
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < itemCount; i++) ...[
                    if (i > 0) SizedBox(width: spacing),
                    itemBuilder(i),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
}
