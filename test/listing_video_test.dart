import 'dart:async';

import 'package:desapego_pmmg/listing_video.dart';
import 'package:desapego_pmmg/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:video_player_platform_interface/video_player_platform_interface.dart';
import 'package:visibility_detector/visibility_detector.dart';

/// Simula um vídeo vertical de celular (9:16) e anota o que foi pedido.
class FakeVideos extends VideoPlayerPlatform {
  final calls = <String>[];
  final alive = <int>{};
  int _next = 0;

  @override
  Future<void> init() async {}
  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    alive.add(_next);
    return _next++;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => Stream.value(VideoEvent(
      eventType: VideoEventType.initialized,
      size: const Size(900, 1600),
      duration: const Duration(seconds: 5)));
  @override
  Future<void> dispose(int playerId) async => alive.remove(playerId);
  @override
  Future<void> play(int playerId) async => calls.add('play $playerId');
  @override
  Future<void> pause(int playerId) async => calls.add('pause $playerId');
  @override
  Future<void> setLooping(int playerId, bool looping) async =>
      calls.add('loop $playerId $looping');
  @override
  Future<void> setVolume(int playerId, double volume) async =>
      calls.add('volume $playerId $volume');
  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}
  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}
  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;
  @override
  Widget buildViewWithOptions(VideoViewOptions options) =>
      const SizedBox.expand();
}

Product product(String url) => Product(
    id: '1',
    title: 'Teste',
    category: 'Serviços',
    price: 0,
    city: '',
    ownerId: '100',
    videoUrl: url);

void main() {
  late FakeVideos videos;
  setUp(() {
    VideoPlayerPlatform.instance = videos = FakeVideos();
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
  });

  testWidgets('card: segue a altura do vídeo e toca só enquanto visível',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 700);
    addTearDown(tester.view.reset);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    var opened = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          controller: scroll,
          child: Column(children: [
            const SizedBox(height: 1000),
            SizedBox(
                width: 180,
                child: ProductCard(
                    product: product('https://x/card.mp4'),
                    onTap: () => opened++)),
            const SizedBox(height: 1500),
          ]),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 50));
    expect(videos.alive, isEmpty, reason: 'fora da tela não carrega');

    scroll.jumpTo(900);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(videos.alive, {0});
    expect(videos.calls,
        containsAllInOrder(['volume 0 0.0', 'loop 0 true', 'play 0']));
    final size = tester.getSize(find.byType(AutoplayVideo));
    expect(size.width / size.height, closeTo(9 / 16, .01));

    await tester.tapAt(tester.getCenter(find.byType(AutoplayVideo)));
    expect(opened, 1);

    scroll.jumpTo(0);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    // O encerramento do player espera por eventos fora do relógio do teste.
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
    }
    expect(videos.alive, isEmpty, reason: 'liberado ao sair da tela');
    // O espaço não muda, para a rolagem não pular.
    expect(tester.getSize(find.byType(AutoplayVideo)), size);
    expect(tester.takeException(), isNull);
  });

  testWidgets('modal: segue a altura do vídeo e só toca ao pedir',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(375, 1000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ProductDetailSheet(product: product('https://x/m.mp4')))));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final size = tester.getSize(find.byType(ListingVideoPlayer));
    expect(size.width, 375);
    expect(size.height, closeTo(375 * 16 / 9, 1));
    expect(videos.calls, isNot(contains('play 0')));

    await tester.tap(find.byTooltip('Reproduzir vídeo'));
    await tester.pump();
    expect(videos.calls, contains('play 0'));
    expect(find.byTooltip('Pausar vídeo'), findsOneWidget);
    await tester.tap(find.byTooltip('Pausar vídeo'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  test('lê a proporção do vídeo enviado', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    expect(await readVideoRatio('https://x/novo.mp4'), closeTo(9 / 16, .001));
  });
}
