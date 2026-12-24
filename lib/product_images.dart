import 'dart:math' as math;
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'skeleton.dart';

const maxProductPhotos = 6;

class ProductPhoto {
  ProductPhoto(this.data, this.ratio);
  final String data;

  /// Largura dividida pela altura.
  final double ratio;

  /// Decodificada uma única vez, para a foto não piscar ao voltar para ela.
  late final Uint8List? bytes = _decode();

  Uint8List? _decode() {
    try {
      return data.isEmpty ? null : base64Decode(data);
    } on FormatException {
      return null;
    }
  }

  static Future<ProductPhoto> fromBytes(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final ratio = frame.image.width / frame.image.height;
    frame.image.dispose();
    codec.dispose();
    return ProductPhoto(base64Encode(bytes), ratio);
  }

  Map<String, Object> toMap() => {'data': data, 'ratio': ratio};
}

final _extraPhotos = <String, Future<List<ProductPhoto>>>{};

/// Fotos além da capa. Ficam em `productImages/{id}`, fora de `products`, para
/// o catálogo não baixar todas as fotos de todos os anúncios ao abrir.
Future<List<ProductPhoto>> loadExtraPhotos(String productId, int revision) {
  final key = '$productId:$revision';
  return _extraPhotos[key] ??= _fetchExtraPhotos(productId).catchError(
    (Object error) {
      _extraPhotos.remove(key); // Permite tentar de novo.
      throw error;
    },
  );
}

Future<List<ProductPhoto>> _fetchExtraPhotos(String productId) async {
  final snapshot =
      await FirebaseDatabase.instance.ref('productImages/$productId').get();
  return [
    for (final child in snapshot.children)
      if (child.value case final Map value)
        ProductPhoto('${value['data'] ?? ''}',
            (value['ratio'] as num? ?? 1.25).toDouble()),
  ];
}

/// Carrossel infinito: depois da última foto volta à primeira, e vice-versa.
class PhotoCarousel extends StatefulWidget {
  const PhotoCarousel(
      {required this.cover,
      required this.count,
      required this.loadExtras,
      required this.fallback,
      this.adaptHeight = false,
      this.fillAvailable = false,
      this.showArrows = false,
      super.key});
  final ProductPhoto cover;
  final int count;
  final Future<List<ProductPhoto>> Function() loadExtras;
  final Widget fallback;

  /// Ajusta a altura à foto exibida. Sem isso, mantém a proporção da capa.
  final bool adaptHeight;
  final bool fillAvailable;

  /// Setas para passar e voltar as fotos com o mouse.
  final bool showArrows;

  @override
  State<PhotoCarousel> createState() => _PhotoCarouselState();
}

class _PhotoCarouselState extends State<PhotoCarousel> {
  // Começa longe do início para poder voltar a partir da primeira foto.
  late final _controller = PageController(initialPage: widget.count * 1000);
  int _index = 0;
  List<ProductPhoto>? _extras;
  bool _loading = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (widget.adaptHeight) _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading || _extras != null) return;
    _loading = true;
    try {
      final extras = await widget.loadExtras();
      if (mounted) setState(() => _extras = extras);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      _loading = false;
    }
  }

  ProductPhoto? _photo(int index) {
    if (index == 0) return widget.cover;
    final extras = _extras;
    return extras != null && index <= extras.length ? extras[index - 1] : null;
  }

  Widget _page(int index) {
    final photo = _photo(index);
    if (photo != null) {
      return MemoryPhoto(
          bytes: photo.bytes,
          fallback: widget.fallback,
          fit: widget.fillAvailable ? BoxFit.contain : BoxFit.cover);
    }
    if (_extras != null) return widget.fallback;
    if (_failed) {
      return Center(
        child: IconButton(
          tooltip: 'Carregar foto novamente',
          icon: const Icon(Icons.refresh),
          onPressed: () {
            setState(() => _failed = false);
            _load();
          },
        ),
      );
    }
    _load(); // Só é chamado quando alguém começa a deslizar.
    return const SkeletonBox.fill();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final photo = widget.adaptHeight ? _photo(_index) : null;
          final ratio = (photo ?? widget.cover).ratio.clamp(.4, 3.0);
          final height = widget.fillAvailable && constraints.hasBoundedHeight
              ? constraints.maxHeight
              : constraints.maxWidth / ratio;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            width: constraints.maxWidth,
            height: height,
            child: Stack(fit: StackFit.expand, children: [
              ScrollConfiguration(
                // Na web, o padrão não permite arrastar com o mouse.
                behavior: ScrollConfiguration.of(context).copyWith(
                    scrollbars: false,
                    dragDevices: PointerDeviceKind.values.toSet()),
                child: PageView.builder(
                  controller: _controller,
                  onPageChanged: (page) =>
                      setState(() => _index = page % widget.count),
                  itemBuilder: (_, page) => _page(page % widget.count),
                ),
              ),
              Positioned(left: 0, right: 0, bottom: 9, child: _dots()),
              if (widget.showArrows) ...[
                _arrow(context, height, next: false),
                _arrow(context, height, next: true),
              ],
            ]),
          );
        },
      );

  Widget _arrow(BuildContext context, double height, {required bool next}) {
    const size = 44.0, duration = Duration(milliseconds: 280);
    // No meio da foto, mas sempre à vista quando ela é mais alta que a tela.
    final center = math.min(height / 2, MediaQuery.sizeOf(context).height * .4);
    return Positioned(
      top: center - size / 2,
      left: next ? null : 12,
      right: next ? 12 : null,
      child: IconButton(
        tooltip: next ? 'Próxima foto' : 'Foto anterior',
        onPressed: () => next
            ? _controller.nextPage(duration: duration, curve: Curves.easeOut)
            : _controller.previousPage(
                duration: duration, curve: Curves.easeOut),
        style: IconButton.styleFrom(
            backgroundColor: Colors.white.withValues(alpha: .92),
            foregroundColor: const Color(0xFF151412),
            elevation: 3,
            shadowColor: Colors.black54,
            fixedSize: const Size.square(size)),
        icon: Icon(next ? Icons.chevron_right : Icons.chevron_left, size: 28),
      ),
    );
  }

  Widget _dots() => IgnorePointer(
        child: Semantics(
          label: 'Foto ${_index + 1} de ${widget.count}',
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < widget.count; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                margin: const EdgeInsets.symmetric(horizontal: 2.5),
                width: i == _index ? 16 : 6,
                height: 6,
                decoration: BoxDecoration(
                    color: i == _index ? Colors.white : Colors.white70,
                    borderRadius: BorderRadius.circular(3),
                    boxShadow: const [
                      BoxShadow(color: Colors.black45, blurRadius: 3)
                    ]),
              ),
          ]),
        ),
      );
}

/// Grade de fotos do formulário: adiciona, remove e ordena arrastando. A
/// primeira foto é a capa.
class PhotoPickerGrid extends StatelessWidget {
  const PhotoPickerGrid(
      {required this.photos,
      required this.onAdd,
      required this.onRemove,
      required this.onMove,
      this.busy = false,
      super.key});
  final List<ProductPhoto> photos;
  final VoidCallback onAdd;
  final ValueChanged<ProductPhoto> onRemove;

  /// Leva a foto para a posição informada.
  final void Function(ProductPhoto photo, int index) onMove;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      LayoutBuilder(builder: (context, constraints) {
        final size = ((constraints.maxWidth - 20) / 3).floorToDouble();
        return Wrap(spacing: 10, runSpacing: 10, children: [
          for (final photo in photos)
            SizedBox.square(
              key: ObjectKey(photo),
              dimension: size,
              child: _draggable(photo, size, colors),
            ),
          if (photos.length < maxProductPhotos)
            SizedBox(
              width: photos.isEmpty ? constraints.maxWidth : size,
              height: photos.isEmpty ? 130 : size,
              child: Material(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: const BorderSide(color: Color(0xFFDDD5BC))),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: busy ? null : onAdd,
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_photo_alternate_outlined,
                            size: 32, color: colors.primary),
                        const SizedBox(height: 4),
                        Text(photos.isEmpty ? 'Adicionar fotos' : 'Adicionar',
                            style: const TextStyle(fontSize: 13)),
                      ]),
                ),
              ),
            ),
        ]);
      }),
      const SizedBox(height: 6),
      Text(
        photos.length > 1
            ? '${photos.length} de $maxProductPhotos fotos. ${_longPress ? 'Segure e arraste' : 'Arraste'} para mudar a ordem. A primeira é a capa; tocar em uma foto também a torna capa.'
            : '${photos.length} de $maxProductPhotos fotos',
        style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
      ),
    ]);
  }

  /// No celular, é preciso segurar a foto, para não atrapalhar a rolagem.
  static bool get _longPress =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  Widget _draggable(ProductPhoto photo, double size, ColorScheme colors) {
    final thumbnail = _thumbnail(photo, colors);
    final feedback = SizedBox.square(
      dimension: size,
      child: Material(
        elevation: 10,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: _image(photo),
      ),
    );
    final placeholder = Opacity(opacity: .3, child: thumbnail);
    final maxDrags = busy || photos.length < 2 ? 0 : 1;
    return DragTarget<ProductPhoto>(
      // Reordena durante o arraste, para mostrar como vai ficar.
      onWillAcceptWithDetails: (details) {
        final dragged = details.data;
        if (!photos.contains(dragged)) return false;
        if (dragged != photo) onMove(dragged, photos.indexOf(photo));
        return true;
      },
      builder: (_, __, ___) => _longPress
          ? LongPressDraggable<ProductPhoto>(
              data: photo,
              delay: const Duration(milliseconds: 250),
              maxSimultaneousDrags: maxDrags,
              feedback: feedback,
              childWhenDragging: placeholder,
              child: thumbnail)
          : Draggable<ProductPhoto>(
              data: photo,
              maxSimultaneousDrags: maxDrags,
              feedback: feedback,
              childWhenDragging: placeholder,
              child: thumbnail),
    );
  }

  Widget _image(ProductPhoto photo) => MemoryPhoto(
      bytes: photo.bytes, fallback: const Icon(Icons.broken_image_outlined));

  Widget _thumbnail(ProductPhoto photo, ColorScheme colors) => ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(fit: StackFit.expand, children: [
          GestureDetector(
            onTap: busy ? null : () => onMove(photo, 0),
            child: _image(photo),
          ),
          if (photo == photos.first)
            Positioned(
              left: 6,
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                    color: colors.primary,
                    borderRadius: BorderRadius.circular(10)),
                child: const Text('Capa',
                    style: TextStyle(color: Colors.white, fontSize: 11)),
              ),
            ),
          Positioned(
            top: 2,
            right: 2,
            child: IconButton.filled(
              tooltip: 'Remover foto',
              onPressed: busy ? null : () => onRemove(photo),
              iconSize: 16,
              constraints: const BoxConstraints.tightFor(width: 30, height: 30),
              padding: EdgeInsets.zero,
              style: IconButton.styleFrom(
                  backgroundColor: Colors.black54,
                  foregroundColor: Colors.white,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap),
              icon: const Icon(Icons.close),
            ),
          ),
        ]),
      );
}
