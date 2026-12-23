import 'dart:async';

import 'package:desapego_pmmg/main.dart';
import 'package:desapego_pmmg/notifications.dart';
import 'package:desapego_pmmg/side_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (screen, width) in [
    (1600.0, 480.0),
    (920.0, sidePanelMinWidth),
    (390.0, 390.0),
  ]) {
    testWidgets('painel de notificações em tela de $screen', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(screen, 800);
      addTearDown(tester.view.reset);
      final center = NotificationCenter(
          userId: 'eu',
          notifications: Stream.value(const []),
          seenAt: Stream.value(0),
          saveSeenAt: (_) async {});
      addTearDown(center.dispose);
      await tester.pumpWidget(MaterialApp(
          home: Builder(
              builder: (context) => TextButton(
                  onPressed: () => unawaited(showSidePanel(
                      context, (_) => NotificationsScreen(center: center))),
                  child: const Text('abrir')))));
      final panel = find.byType(NotificationsScreen);

      Future<void> open() async {
        await tester.tap(find.text('abrir'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        final start = tester.getTopLeft(panel).dx;
        await tester.pumpAndSettle();
        expect(start, greaterThan(tester.getTopLeft(panel).dx));
      }

      await open();
      expect(
          tester.getRect(panel), Rect.fromLTWH(screen - width, 0, width, 800));
      await tester.tap(find.byTooltip('Fechar notificações'));
      await tester.pumpAndSettle();
      expect(panel, findsNothing);

      if (width < screen) {
        await open();
        await tester.tapAt(const Offset(20, 400));
        await tester.pumpAndSettle();
        expect(panel, findsNothing);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
