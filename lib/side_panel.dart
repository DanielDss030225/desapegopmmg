import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'layout.dart';

/// Parte da tela ocupada pelo painel no computador.
const sidePanelFraction = .3;

/// Abaixo disso o texto fica espremido.
const sidePanelMinWidth = 320.0;

/// Abre um painel que desliza da direita para a esquerda. No celular ocupa a
/// tela toda; tocar fora dele, ou Esc, fecha.
Future<void> showSidePanel(BuildContext context, WidgetBuilder builder) =>
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Fechar',
      barrierColor: Colors.black45,
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (context, _, __) {
        final screen = MediaQuery.sizeOf(context).width;
        return Align(
          alignment: Alignment.centerRight,
          child: SizedBox(
            width: isWideLayout(context)
                ? math.max(screen * sidePanelFraction, sidePanelMinWidth)
                : screen,
            height: double.infinity,
            child: Material(elevation: 12, child: builder(context)),
          ),
        );
      },
      transitionBuilder: (_, animation, __, child) => SlideTransition(
        position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(
            CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
                reverseCurve: Curves.easeInCubic)),
        child: child,
      ),
    );
