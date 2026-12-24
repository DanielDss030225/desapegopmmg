import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'layout.dart';

const _base = Color(0xFFE5DECE);
const _highlight = Color(0xFFF8F7F3);
const _cardSurface = Color(0xFFF3F0E9);
const _cardOutline = Color(0xFFE5DECE);

/// Bloco com brilho animado que ocupa o lugar de um elemento em carregamento.
/// Sem [width], ocupa toda a largura disponível.
class SkeletonBox extends StatefulWidget {
  const SkeletonBox(
      {this.width = double.infinity,
      this.height = 14,
      this.radius = 8,
      super.key});

  const SkeletonBox.circle(double size, {super.key})
      : width = size,
        height = size,
        radius = size / 2;

  /// Preenche todo o espaço definido pelo widget pai.
  const SkeletonBox.fill({super.key})
      : width = double.infinity,
        height = double.infinity,
        radius = 0;

  final double width, height, radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1300));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respeita a opção de reduzir animações do sistema.
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _controller,
        child: SizedBox(width: widget.width, height: widget.height),
        builder: (context, child) {
          final x = _controller.value * 4 - 2;
          return DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.radius),
              gradient: LinearGradient(
                begin: Alignment(x - 1, 0),
                end: Alignment(x + 1, 0),
                colors: const [_base, _highlight, _base],
              ),
            ),
            child: child,
          );
        },
      );
}

/// Imagem em base64 que mostra um skeleton até ser decodificada.
class Base64Image extends StatefulWidget {
  const Base64Image(
      {required this.data,
      required this.fallback,
      this.fit = BoxFit.cover,
      super.key});
  final String data;
  final Widget fallback;
  final BoxFit fit;

  @override
  State<Base64Image> createState() => _Base64ImageState();
}

class _Base64ImageState extends State<Base64Image> {
  // Guardar os bytes evita decodificar (e piscar) a cada rebuild da tela.
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  @override
  void didUpdateWidget(covariant Base64Image oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data != widget.data) _decode();
  }

  void _decode() {
    try {
      _bytes = widget.data.isEmpty ? null : base64Decode(widget.data);
    } on FormatException {
      _bytes = null;
    }
  }

  @override
  Widget build(BuildContext context) =>
      MemoryPhoto(bytes: _bytes, fallback: widget.fallback, fit: widget.fit);
}

/// Foto já em memória, com skeleton até ser decodificada.
class MemoryPhoto extends StatelessWidget {
  const MemoryPhoto(
      {required this.bytes,
      required this.fallback,
      this.fit = BoxFit.cover,
      super.key});
  final Uint8List? bytes;
  final Widget fallback;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final bytes = this.bytes;
    if (bytes == null) return fallback;
    return Image.memory(
      bytes,
      fit: fit,
      frameBuilder: (_, child, frame, wasSynchronouslyLoaded) =>
          wasSynchronouslyLoaded || frame != null
              ? child
              : const SkeletonBox.fill(),
      errorBuilder: (_, __, ___) => fallback,
    );
  }
}

/// Mesmo formato do card de anúncio do catálogo.
class ProductCardSkeleton extends StatelessWidget {
  const ProductCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
            color: _cardSurface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _cardOutline)),
        clipBehavior: Clip.antiAlias,
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(aspectRatio: 1.25, child: SkeletonBox.fill()),
            Padding(
              padding: EdgeInsets.fromLTRB(11, 12, 11, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(height: 15),
                  SizedBox(height: 9),
                  SkeletonBox(width: 70, height: 20),
                  SizedBox(height: 10),
                  SkeletonBox(width: 100, height: 11),
                  SizedBox(height: 10),
                  SkeletonBox(width: 60, height: 11),
                ],
              ),
            ),
          ],
        ),
      );
}

/// Grade com as mesmas colunas da de anúncios.
class ProductGridSkeleton extends StatelessWidget {
  const ProductGridSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Carregando anúncios',
        child: LayoutBuilder(builder: (context, constraints) {
          final columns = gridColumns(context);
          final spacing = isWideLayout(context) ? 20.0 : 12.0;
          final cardWidth =
              ((constraints.maxWidth - spacing * (columns - 1)) / columns)
                  .floorToDouble();
          return Wrap(
            spacing: spacing,
            runSpacing: spacing + 2,
            children: [
              for (var i = 0; i < (columns == 4 ? 8 : 6); i++)
                SizedBox(width: cardWidth, child: const ProductCardSkeleton()),
            ],
          );
        }),
      );
}

/// Linhas com miniatura, título e subtítulo.
class ListSkeleton extends StatelessWidget {
  const ListSkeleton({this.items = 3, this.circle = false, super.key});
  final int items;
  final bool circle;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Carregando lista',
        child: Column(
          children: [
            for (var i = 0; i < items; i++)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: EdgeInsets.symmetric(
                    horizontal: circle ? 4 : 16, vertical: 10),
                decoration: circle
                    ? null
                    : BoxDecoration(
                        color: _cardSurface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: _cardOutline)),
                child: Row(children: [
                  circle
                      ? const SkeletonBox.circle(40)
                      : const SkeletonBox(width: 52, height: 52),
                  const SizedBox(width: 16),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonBox(width: 150, height: 15),
                        SizedBox(height: 8),
                        SkeletonBox(width: 95, height: 12),
                      ],
                    ),
                  ),
                ]),
              ),
          ],
        ),
      );
}
