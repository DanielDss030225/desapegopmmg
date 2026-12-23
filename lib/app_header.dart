import 'package:flutter/material.dart';

/// Cabeçalho fixo: logo à esquerda e lupa que revela o campo de pesquisa.
class AppHeader extends StatefulWidget {
  const AppHeader(
      {required this.logo,
      required this.onLogoTap,
      required this.onSearchOpened,
      required this.onSearch,
      super.key});
  final Widget logo;
  final VoidCallback onLogoTap, onSearchOpened;

  /// Recebe o texto a cada mudança, e vazio quando a pesquisa é fechada.
  final ValueChanged<String> onSearch;

  @override
  State<AppHeader> createState() => AppHeaderState();
}

class AppHeaderState extends State<AppHeader>
    with SingleTickerProviderStateMixin {
  static const _duration = Duration(milliseconds: 280);
  final _text = TextEditingController();
  final _focus = FocusNode();
  late final _animation = AnimationController(vsync: this, duration: _duration);
  late final _curve = CurvedAnimation(
      parent: _animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic);
  bool _open = false;

  @override
  void dispose() {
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

  /// Recolhe e limpa a pesquisa, se estiver aberta.
  void close() {
    if (!_open) return;
    setState(() => _open = false);
    _focus.unfocus();
    _animation.reverse();
    if (_text.text.isNotEmpty) {
      _text.clear();
      widget.onSearch('');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.scaffoldBackgroundColor,
      elevation: 2,
      shadowColor: Colors.black26,
      surfaceTintColor: Colors.transparent,
      child: SafeArea(
        bottom: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            height: 60,
            child: Padding(
              padding: const EdgeInsets.only(left: 12, right: 10),
              child: Row(children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Tooltip(
                      message: 'Recarregar a tela inicial',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          close();
                          widget.onLogoTap();
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: FittedBox(
                              fit: BoxFit.scaleDown, child: widget.logo),
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: _open ? 'Fechar pesquisa' : 'Pesquisar',
                  color: theme.colorScheme.primary,
                  iconSize: 28,
                  onPressed: _toggle,
                  icon: AnimatedSwitcher(
                    duration: _duration,
                    transitionBuilder: (child, animation) => ScaleTransition(
                        scale: animation,
                        child:
                            FadeTransition(opacity: animation, child: child)),
                    child: Icon(_open ? Icons.close : Icons.search,
                        key: ValueKey(_open)),
                  ),
                ),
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
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
                    child: TextField(
                      controller: _text,
                      focusNode: _focus,
                      onChanged: widget.onSearch,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                          hintText: 'Buscar anúncios',
                          prefixIcon: Icon(Icons.search,
                              color: theme.colorScheme.primary)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
