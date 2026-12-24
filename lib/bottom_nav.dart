import 'package:flutter/material.dart';

/// Barra inferior com o botão central elevado em um arco.
///
/// O arco passa por cima do conteúdo: use com `extendBody: true` e reserve
/// apenas [barHeight] na parte de baixo da tela.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav(
      {required this.catalogSelected,
      required this.onCatalog,
      required this.onAnnounce,
      required this.onProfile,
      this.guest = false,
      super.key});
  static const barHeight = 58.0;
  static const bumpHeight = 18.0;

  final bool catalogSelected;

  /// Visitante: mostra "Entrar" no lugar de "Perfil".
  final bool guest;
  final VoidCallback onCatalog, onAnnounce, onProfile;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.paddingOf(context).bottom;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: SizedBox(
        height: barHeight + bumpHeight + inset,
        child: CustomPaint(
          painter: const _NavPainter(),
          child: Padding(
            padding: EdgeInsets.only(bottom: inset),
            child: Material(
              type: MaterialType.transparency,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(
                  child: _NavItem(
                      icon: Icons.grid_view_outlined,
                      selectedIcon: Icons.grid_view,
                      label: 'Catálogo',
                      selected: catalogSelected,
                      onTap: onCatalog),
                ),
                _AnnounceButton(onTap: onAnnounce),
                Expanded(
                  child: _NavItem(
                      icon: guest ? Icons.login : Icons.person_outline,
                      selectedIcon: Icons.person,
                      label: guest ? 'Entrar' : 'Perfil',
                      selected: !catalogSelected,
                      onTap: onProfile),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem(
      {required this.icon,
      required this.selectedIcon,
      required this.label,
      required this.selected,
      required this.onTap});
  final IconData icon, selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: InkResponse(
        onTap: onTap,
        radius: 48,
        child: SizedBox(
          height: AppBottomNav.barHeight,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              width: 52,
              height: 26,
              decoration: BoxDecoration(
                  color: selected
                      ? const Color(0xFFCAC3A9)
                      : const Color(0x00CAC3A9),
                  borderRadius: BorderRadius.circular(13)),
              child: Icon(selected ? selectedIcon : icon,
                  color: colors.onSurface, size: 21),
            ),
            const SizedBox(height: 3),
            Text(label,
                maxLines: 1,
                style: TextStyle(
                    fontSize: 11,
                    color: colors.onSurface,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
          ]),
        ),
      ),
    );
  }
}

class _AnnounceButton extends StatelessWidget {
  const _AnnounceButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      child: InkResponse(
        onTap: onTap,
        radius: 44,
        child: SizedBox(
          width: 84,
          height: AppBottomNav.barHeight + AppBottomNav.bumpHeight,
          child: Column(children: [
            const SizedBox(height: 8),
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                  color: colors.primary,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                        color: colors.primary.withValues(alpha: .30),
                        blurRadius: 6,
                        offset: const Offset(0, 2))
                  ]),
              child: const Icon(Icons.add, color: Colors.white, size: 26),
            ),
            const SizedBox(height: 4),
            Text('Anunciar',
                maxLines: 1,
                style: TextStyle(
                    fontSize: 11,
                    color: colors.onSurface,
                    fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }
}

class _NavPainter extends CustomPainter {
  const _NavPainter();

  static Path _shape(Size size) {
    const top = AppBottomNav.bumpHeight;
    final center = size.width / 2;
    return Path()
      ..moveTo(0, top)
      ..lineTo(center - 60, top)
      ..cubicTo(center - 38, top, center - 34, 0, center, 0)
      ..cubicTo(center + 34, 0, center + 38, top, center + 60, top)
      ..lineTo(size.width, top)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final shape = _shape(size);
    canvas
      ..drawPath(
          shape.shift(const Offset(0, -1)),
          Paint()
            ..color = const Color(0x1F000000)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4))
      ..drawPath(shape, Paint()..color = const Color(0xFFF3F0E9));
  }

  // Ao lado do arco, os toques passam para o conteúdo que está atrás.
  @override
  bool hitTest(Offset position) => position.dy >= AppBottomNav.bumpHeight;

  @override
  bool shouldRepaint(_NavPainter oldDelegate) => false;
}
