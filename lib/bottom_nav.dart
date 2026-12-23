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
      super.key});
  static const barHeight = 72.0;
  static const bumpHeight = 26.0;

  final bool catalogSelected;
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
                      icon: Icons.person_outline,
                      selectedIcon: Icons.person,
                      label: 'Perfil',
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
              width: 64,
              height: 32,
              decoration: BoxDecoration(
                  color: selected
                      ? colors.secondaryContainer
                      : colors.secondaryContainer.withValues(alpha: 0),
                  borderRadius: BorderRadius.circular(16)),
              child:
                  Icon(selected ? selectedIcon : icon, color: colors.onSurface),
            ),
            const SizedBox(height: 4),
            Text(label,
                maxLines: 1,
                style: TextStyle(
                    fontSize: 12,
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
        radius: 52,
        child: SizedBox(
          width: 104,
          height: AppBottomNav.barHeight + AppBottomNav.bumpHeight,
          child: Column(children: [
            const SizedBox(height: 14),
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                  color: colors.primary,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                        color: colors.primary.withValues(alpha: .35),
                        blurRadius: 8,
                        offset: const Offset(0, 3))
                  ]),
              child: const Icon(Icons.add, color: Colors.white, size: 32),
            ),
            const SizedBox(height: 5),
            Text('Anunciar',
                maxLines: 1,
                style: TextStyle(
                    fontSize: 12,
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
      ..lineTo(center - 78, top)
      ..cubicTo(center - 50, top, center - 44, 0, center, 0)
      ..cubicTo(center + 44, 0, center + 50, top, center + 78, top)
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
            ..color = const Color(0x33000000)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5))
      ..drawPath(shape, Paint()..color = Colors.white);
  }

  // Ao lado do arco, os toques passam para o conteúdo que está atrás.
  @override
  bool hitTest(Offset position) => position.dy >= AppBottomNav.bumpHeight;

  @override
  bool shouldRepaint(_NavPainter oldDelegate) => false;
}
