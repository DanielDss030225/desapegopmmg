import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:visibility_detector/visibility_detector.dart';

const _ink = Color(0xFF151412);

// Proporção dos vídeos já abertos, para o espaço certo ser reservado na hora.
final _knownRatios = <String, double>{};

/// Largura dividida pela altura do vídeo em [url]; 0 se não der para ler.
Future<double> readVideoRatio(String url) async {
  final controller = VideoPlayerController.networkUrl(Uri.parse(url));
  try {
    await controller.initialize().timeout(const Duration(seconds: 10));
    return _knownRatios[url] = controller.value.aspectRatio;
  } catch (_) {
    return 0;
  } finally {
    unawaited(controller.dispose());
  }
}

/// Reserva a altura do vídeo pela proporção, com os mesmos limites das fotos.
class _VideoSpace extends StatelessWidget {
  const _VideoSpace(
      {required this.url,
      required this.savedRatio,
      required this.controller,
      required this.child});
  final String url;
  final double savedRatio;
  final VideoPlayerController? controller;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final value = controller?.value;
    if (value != null && value.isInitialized) {
      _knownRatios[url] = value.aspectRatio;
    }
    final ratio = _knownRatios[url] ?? (savedRatio > 0 ? savedRatio : 1.0);
    return AspectRatio(aspectRatio: ratio.clamp(.4, 3.0), child: child);
  }
}

Widget _fitted(VideoPlayerController controller) => Center(
      child: AspectRatio(
          aspectRatio: controller.value.aspectRatio,
          child: VideoPlayer(controller)),
    );

/// Vídeo do card: toca sozinho, sem som e em repetição enquanto está visível.
///
/// O som desligado é exigência dos navegadores para tocar sem um toque. Fora da
/// tela o vídeo é liberado, porque os aparelhos só aguentam poucos por vez.
class AutoplayVideo extends StatefulWidget {
  const AutoplayVideo({required this.url, this.aspectRatio = 0, super.key});
  final String url;

  /// Proporção gravada no anúncio; 0 se não for conhecida.
  final double aspectRatio;

  @override
  State<AutoplayVideo> createState() => _AutoplayVideoState();
}

class _AutoplayVideoState extends State<AutoplayVideo> {
  final _visibilityKey = UniqueKey();
  VideoPlayerController? _controller;
  bool _failed = false;

  void _onVisibility(VisibilityInfo info) {
    if (!mounted) return;
    if (info.visibleFraction > 0) {
      if (_controller == null) _start();
    } else {
      _stop();
    }
  }

  Future<void> _start() async {
    final controller = VideoPlayerController.networkUrl(Uri.parse(widget.url),
        // Não interrompe a música que a pessoa estiver ouvindo.
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true));
    _controller = controller;
    _failed = false;
    try {
      await controller.initialize();
      if (_controller != controller) return;
      await controller.setVolume(0);
      await controller.setLooping(true);
      if (_controller != controller) return;
      setState(() {});
      await controller.play();
    } catch (error) {
      debugPrint('Vídeo do card não abriu: $error');
      if (mounted && _controller == controller) setState(() => _failed = true);
    }
  }

  void _stop() {
    final controller = _controller;
    if (controller == null) return;
    setState(() => _controller = null);
    // Só depois de a tela deixar de usá-lo.
    WidgetsBinding.instance
        .addPostFrameCallback((_) => unawaited(controller.dispose()));
  }

  @override
  void didUpdateWidget(covariant AutoplayVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url && _controller != null) {
      _stop();
      _start();
    }
  }

  @override
  void dispose() {
    final controller = _controller;
    _controller = null;
    if (controller != null) unawaited(controller.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final ready = controller != null && controller.value.isInitialized;
    return VisibilityDetector(
      key: _visibilityKey,
      onVisibilityChanged: _onVisibility,
      child: _VideoSpace(
        url: widget.url,
        savedRatio: widget.aspectRatio,
        controller: controller,
        child: ColoredBox(
          color: _ink,
          child: ready && !_failed
              // O toque vai para o card, que abre o anúncio.
              ? IgnorePointer(child: _fitted(controller))
              : Center(
                  child: _failed
                      ? const Icon(Icons.play_circle_outline,
                          size: 52, color: Colors.white)
                      : const SizedBox.square(
                          dimension: 28,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.5, color: Colors.white54))),
        ),
      ),
    );
  }
}

/// Vídeo dos detalhes do anúncio, com som e botão de reproduzir.
class ListingVideoPlayer extends StatefulWidget {
  const ListingVideoPlayer(
      {required this.url, this.aspectRatio = 0, this.fill = false, super.key});
  final String url;

  /// Proporção gravada no anúncio; 0 se não for conhecida.
  final double aspectRatio;

  /// Ocupa todo o espaço disponível, em vez de seguir a altura do vídeo.
  final bool fill;

  @override
  State<ListingVideoPlayer> createState() => _ListingVideoPlayerState();
}

class _ListingVideoPlayerState extends State<ListingVideoPlayer> {
  late final VideoPlayerController _controller =
      VideoPlayerController.networkUrl(Uri.parse(widget.url))
        ..initialize().then((_) {
          if (mounted) setState(() {});
        }).catchError((Object _) {
          if (mounted) setState(() {});
        });

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _content() {
    if (_controller.value.hasError) {
      return const Center(
          child: Text('Não foi possível abrir o vídeo.',
              style: TextStyle(color: Colors.white)));
    }
    if (!_controller.value.isInitialized) {
      return const Center(
          child: CircularProgressIndicator(color: Colors.white));
    }
    return Stack(alignment: Alignment.center, children: [
      GestureDetector(
        onTap: () {
          if (_controller.value.isPlaying) {
            _controller.pause();
          } else {
            _controller.play();
          }
        },
        child: _fitted(_controller),
      ),
      // O botão de play só aparece enquanto o vídeo está pausado.
      ValueListenableBuilder(
        valueListenable: _controller,
        builder: (_, value, __) => value.isPlaying
            ? const SizedBox.shrink()
            : IconButton.filled(
                tooltip: 'Reproduzir vídeo',
                onPressed: _controller.play,
                iconSize: 34,
                icon: const Icon(Icons.play_arrow),
              ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final content = ColoredBox(color: _ink, child: _content());
    return widget.fill
        ? content
        : _VideoSpace(
            url: widget.url,
            savedRatio: widget.aspectRatio,
            controller: _controller,
            child: content);
  }
}
