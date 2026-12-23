import 'package:flutter/material.dart';

import 'layout.dart';

/// Cabeçalho fixo. No celular, uma lupa revela o campo de pesquisa; no
/// computador, ele fica sempre visível ao lado da logo, seguido do menu.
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

  void _onWideSearch(String query) {
    // O campo também aparece no perfil, mas os resultados são do catálogo.
    if (query.isNotEmpty) widget.onSearchOpened();
    widget.onSearch(query);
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
                  onChanged: _onWideSearch,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                      isDense: true,
                      hintText: 'Buscar anúncios',
                      prefixIcon:
                          Icon(Icons.search, color: theme.colorScheme.primary),
                      suffixIcon: _text.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Limpar pesquisa',
                              icon: const Icon(Icons.close),
                              onPressed: close)),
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
      color: theme.scaffoldBackgroundColor,
      elevation: 2,
      shadowColor: Colors.black26,
      surfaceTintColor: Colors.transparent,
      child: SafeArea(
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
                        color: theme.colorScheme.primary,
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
    final colors = Theme.of(context).colorScheme;
    // Em janelas médias, só o ícone, para sobrar espaço para a pesquisa.
    final showLabel = MediaQuery.sizeOf(context).width >= 1180;
    return Semantics(
      button: true,
      selected: selected,
      label: showLabel ? null : label,
      child: Tooltip(
        message: showLabel ? '' : label,
        child: Material(
          color: selected ? colors.secondaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                IconTheme.merge(
                    data: IconThemeData(color: colors.onSurface), child: icon),
                if (showLabel) ...[
                  const SizedBox(width: 8),
                  Text(label,
                      style: TextStyle(
                          color: colors.onSurface,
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
