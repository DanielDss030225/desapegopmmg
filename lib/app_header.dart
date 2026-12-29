import 'dart:async';

import 'package:flutter/material.dart';

import 'layout.dart';

const _headerBg = Color(0xFFDCE7F0);
const _headerBarDark = Color(0xFF110C06);
const _headerInk = Color(0xFF222019);
const _headerActiveLine = Color(0xFF2D6FA8);
const _headerSearchFill = Color(0xFFF3F0E9);
const _headerSearchBorder = Color(0xFFAFC4D5);

/// Cabeçalho fixo do aplicativo. No celular, uma lupa
/// revela o campo de pesquisa; no computador, ele fica sempre visível ao lado
/// da logo, seguido do menu.
class AppHeader extends StatefulWidget {
  const AppHeader(
      {required this.logo,
      required this.onLogoTap,
      required this.onSearchOpened,
      required this.onSearch,
      this.wide = false,
      this.actions = const [],
      this.mobileAction,
      super.key});
  final Widget logo;
  final VoidCallback onLogoTap, onSearchOpened;

  /// Recebe o texto a cada mudança, e vazio quando a pesquisa é fechada.
  final ValueChanged<String> onSearch;

  /// Layout de computador, o único que mostra as [actions].
  final bool wide;
  final List<Widget> actions;
  final Widget? mobileAction;

  @override
  State<AppHeader> createState() => AppHeaderState();
}

class AppHeaderState extends State<AppHeader>
    with SingleTickerProviderStateMixin {
  static const _duration = Duration(milliseconds: 280);
  final _text = TextEditingController();
  final _focus = FocusNode();
  Timer? _searchDebounce;
  late final AnimationController _animation;
  late final CurvedAnimation _curve;
  bool _open = false;

  @override
  void initState() {
    super.initState();
    // Criadas aqui porque o layout de computador pode nunca usá-las.
    _animation = AnimationController(vsync: this, duration: _duration);
    _curve = CurvedAnimation(
        parent: _animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _curve.dispose();
    _animation.dispose();
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  void _toggle() {
    if (_open) {
      close();
      return;
    }
    setState(() => _open = true);
    _animation.forward();
    widget.onSearchOpened();
    // O campo só aceita foco depois de reconstruído como aberto.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _open) _focus.requestFocus();
    });
  }

  @override
  void didUpdateWidget(covariant AppHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Ao estreitar a janela, não esconde uma pesquisa em andamento.
    if (oldWidget.wide && !widget.wide && _text.text.isNotEmpty) {
      _open = true;
      _animation.value = 1;
    }
  }

  /// Limpa a pesquisa e, no celular, recolhe o campo.
  void close() {
    _searchDebounce?.cancel();
    _focus.unfocus();
    if (_open) {
      setState(() => _open = false);
      _animation.reverse();
    }
    if (_text.text.isNotEmpty) {
      _text.clear();
      widget.onSearch('');
    }
  }

  void _submitSearch() {
    _searchDebounce?.cancel();
    final query = _text.text.trim();
    // A pesquisa também funciona quando o campo está aberto no perfil.
    if (query.isNotEmpty) widget.onSearchOpened();
    widget.onSearch(query);
    _focus.unfocus();
  }

  void _searchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      final query = value.trim();
      if (query.isNotEmpty) widget.onSearchOpened();
      widget.onSearch(query);
    });
  }

  Widget _logo() => Tooltip(
        message: 'Recarregar a tela inicial',
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            close();
            widget.onLogoTap();
          },
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: FittedBox(fit: BoxFit.scaleDown, child: widget.logo),
          ),
        ),
      );

  Widget _wideContent(ThemeData theme) => SizedBox(
        height: 76,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: sidePadding(context, 16)),
          child: Row(children: [
            _logo(),
            const SizedBox(width: 20),
            Expanded(
              child: ListenableBuilder(
                listenable: _text,
                builder: (_, __) => TextField(
                  controller: _text,
                  focusNode: _focus,
                  onChanged: _searchChanged,
                  onSubmitted: (_) => _submitSearch(),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: _headerSearchFill,
                      hintText: 'Buscar anúncios',
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide:
                            const BorderSide(color: _headerSearchBorder),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: const BorderSide(
                            color: _headerActiveLine, width: 1.5),
                      ),
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_text.text.isNotEmpty)
                            IconButton(
                              tooltip: 'Limpar pesquisa',
                              icon: const Icon(Icons.close, color: _headerInk),
                              onPressed: close,
                            ),
                          IconButton(
                            tooltip: 'Pesquisar',
                            icon: const Icon(Icons.search,
                                color: _headerActiveLine),
                            onPressed: _submitSearch,
                          ),
                        ],
                      )),
                ),
              ),
            ),
            const SizedBox(width: 20),
            for (final (i, action) in widget.actions.indexed) ...[
              if (i > 0) const SizedBox(width: 6),
              action,
            ],
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: _headerBg,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          SafeArea(
            bottom: false,
            child: widget.wide
                ? _wideContent(theme)
                : Column(mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(
                      height: 60,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 12, right: 10),
                        child: Row(children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: _logo(),
                            ),
                          ),
                          IconButton(
                            tooltip: _open ? 'Fechar pesquisa' : 'Pesquisar',
                            color: _headerInk,
                            iconSize: 28,
                            onPressed: _toggle,
                            icon: AnimatedSwitcher(
                              duration: _duration,
                              transitionBuilder: (child, animation) =>
                                  ScaleTransition(
                                      scale: animation,
                                      child: FadeTransition(
                                          opacity: animation, child: child)),
                              child: Icon(_open ? Icons.close : Icons.search,
                                  key: ValueKey(_open)),
                            ),
                          ),
                          if (widget.mobileAction != null) widget.mobileAction!,
                        ]),
                      ),
                    ),
                    SizeTransition(
                      sizeFactor: _curve,
                      child: FadeTransition(
                        opacity: _curve,
                        child: ExcludeSemantics(
                          excluding: !_open,
                          child: ExcludeFocus(
                            excluding: !_open,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                              child: TextField(
                                controller: _text,
                                focusNode: _focus,
                                onChanged: _searchChanged,
                                onSubmitted: (_) => _submitSearch(),
                                textInputAction: TextInputAction.search,
                                decoration: InputDecoration(
                                  filled: true,
                                  fillColor: _headerSearchFill,
                                  hintText: 'Buscar anúncios',
                                  suffixIcon: IconButton(
                                    tooltip: 'Pesquisar',
                                    icon: const Icon(Icons.search,
                                        color: _headerActiveLine),
                                    onPressed: _submitSearch,
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(18),
                                    borderSide: const BorderSide(
                                        color: _headerSearchBorder),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(18),
                                    borderSide: const BorderSide(
                                        color: _headerActiveLine, width: 1.5),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ]),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 4,
            child: IgnorePointer(
              child: CustomPaint(painter: _HeaderAccentStripePainter()),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderAccentStripePainter extends CustomPainter {
  const _HeaderAccentStripePainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    // Base suave quase da mesma cor do cabeçalho na maior parte da largura.
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFC8D8E5),
    );
    // Listras diagonais escuras na esquerda, clareando suavemente até sumir.
    const stripeWidth = 4.5;
    const gap = 4.5;
    final skew = size.height;
    final limit = (size.width * 0.28).clamp(110.0, 260.0);
    final shader = const LinearGradient(
      colors: [
        _headerBarDark,
        Color(0x80110C06),
        Color(0x00110C06),
      ],
      stops: [0.0, 0.45, 1.0],
    ).createShader(Rect.fromLTWH(0, 0, limit, size.height));
    final stripePaint = Paint()..shader = shader;
    for (var x = -skew; x < limit; x += stripeWidth + gap) {
      final path = Path()
        ..moveTo(x + skew, 0)
        ..lineTo(x + skew + stripeWidth, 0)
        ..lineTo(x + stripeWidth, size.height)
        ..lineTo(x, size.height)
        ..close();
      canvas.drawPath(path, stripePaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Opção do menu no cabeçalho do computador.
class HeaderNavButton extends StatelessWidget {
  const HeaderNavButton(
      {required this.icon,
      required this.label,
      required this.onTap,
      this.selected = false,
      super.key});
  final Widget icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    // Em janelas médias, só o ícone, para sobrar espaço para a pesquisa.
    final showLabel = MediaQuery.sizeOf(context).width >= 1180;
    return Semantics(
      button: true,
      selected: selected,
      label: showLabel ? null : label,
      child: Tooltip(
        message: showLabel ? '' : label,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(4),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            hoverColor: const Color(0x18000000),
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: selected ? _headerActiveLine : Colors.transparent,
                    width: 2.5,
                  ),
                ),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                IconTheme.merge(
                    data: IconThemeData(
                        color: selected ? const Color(0xFF151412) : _headerInk),
                    child: icon),
                if (showLabel) ...[
                  const SizedBox(width: 8),
                  Text(label,
                      style: TextStyle(
                          color:
                              selected ? const Color(0xFF151412) : _headerInk,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500)),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
