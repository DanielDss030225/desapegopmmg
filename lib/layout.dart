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

/// Abre como painel inferior no celular e como modal centralizado no computador.
Future<T?> showAdaptiveModal<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Color? backgroundColor,
  double? elevation,
  bool useSafeArea = true,
  double maxWidth = 560,
}) {
  if (isWideLayout(context)) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    return showDialog<T>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => Dialog(
        backgroundColor: backgroundColor ??
            Theme.of(dialogContext).scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
        elevation: elevation ?? 8,
        insetPadding:
            const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: maxWidth,
            maxHeight: screenHeight * 0.88,
          ),
          child: builder(dialogContext),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: useSafeArea,
    backgroundColor: backgroundColor,
    elevation: elevation,
    builder: builder,
  );
}

/// Faixa horizontal que rola quando não cabe e, no computador, é centralizada.
class HorizontalStrip extends StatelessWidget {
  const HorizontalStrip(
      {required this.itemCount,
      required this.itemBuilder,
      this.spacing = 10,
      this.edgePadding = 0,
      super.key});
  final int itemCount;
  final Widget Function(int index) itemBuilder;
  final double spacing;

  /// Folga antes do primeiro e depois do último item; rola junto com eles.
  final double edgePadding;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) => ScrollConfiguration(
          // Permite arrastar com o mouse quando há muitos itens.
          behavior: ScrollConfiguration.of(context).copyWith(
              scrollbars: false, dragDevices: PointerDeviceKind.values.toSet()),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: edgePadding),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  minWidth:
                      math.max(0, constraints.maxWidth - edgePadding * 2)),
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
