import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

/// Opções de ícone oferecidas ao administrador.
const Map<String, String> categoryIconLabels = {
  'shopping_bag': 'Sacola',
  'checkroom': 'Roupas',
  'chair': 'Casa e móveis',
  'devices': 'Eletrônicos',
  'menu_book': 'Livros',
  'directions_bike': 'Esportes',
  'toys': 'Brinquedos',
  'pets': 'Pets',
  'restaurant': 'Cozinha',
  'gun': 'Armamento',
  'uniform': 'Fardamento',
  'shoes': 'Calçados',
  'watch': 'Relógios e acessórios',
  'car': 'Carros',
  'motorcycle': 'Motos',
  'real_estate': 'Imóveis',
  'tools': 'Ferramentas',
  'games': 'Games',
  'baby': 'Bebê e infantil',
  'beauty': 'Beleza e saúde',
  'category': 'Outros',
};

const Map<String, IconData> _icons = {
  'shopping_bag': Icons.shopping_bag_outlined,
  'checkroom': Icons.checkroom,
  'chair': Icons.chair_alt,
  'devices': Icons.devices,
  'menu_book': Icons.menu_book,
  'directions_bike': Icons.directions_bike,
  'toys': Icons.toys,
  'pets': Icons.pets,
  'restaurant': Icons.restaurant,
  'watch': Icons.watch_outlined,
  'car': Icons.directions_car_outlined,
  'motorcycle': Icons.two_wheeler_outlined,
  'real_estate': Icons.home_work_outlined,
  'tools': Icons.construction_outlined,
  'games': Icons.sports_esports_outlined,
  'baby': Icons.child_friendly_outlined,
  'beauty': Icons.spa_outlined,
};

class CategoryIcon extends StatelessWidget {
  const CategoryIcon(
      {required this.iconKey,
      this.name = '',
      this.color,
      this.size = 24,
      super.key});
  final String iconKey, name;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    var key = iconKey;
    if (!categoryIconLabels.containsKey(key) || key == 'category') {
      // Categorias criadas com o ícone genérico ganham o próprio pelo nome.
      final lowerName = name.trim().toLowerCase();
      if (lowerName.startsWith('armament')) key = 'gun';
      if (lowerName.startsWith('fardament')) key = 'uniform';
      if (lowerName.startsWith(RegExp('cal[çc]ad'))) key = 'shoes';
    }
    // O Flutter não tem estes desenhos; a arma é mais larga que os demais.
    if (key == 'gun') {
      return FaIcon(FontAwesomeIcons.gun, color: color, size: size * .82);
    }
    if (key == 'uniform') {
      return FaIcon(FontAwesomeIcons.vestPatches,
          color: color, size: size * .86);
    }
    if (key == 'shoes') {
      return CustomPaint(
          size: Size.square(size),
          painter: _ShoePainter(
              color ?? IconTheme.of(context).color ?? Colors.black));
    }
    return Icon(_icons[key] ?? Icons.category_outlined,
        color: color, size: size);
  }
}

/// Tênis de perfil, desenhado numa grade de 24 x 24.
class _ShoePainter extends CustomPainter {
  const _ShoePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
        Path()
          ..moveTo(2.5, 7)
          ..quadraticBezierTo(5.5, 10, 9, 6)
          ..lineTo(13.2, 10.6)
          ..cubicTo(15.5, 12.6, 21.5, 11.8, 21.5, 16)
          ..lineTo(21.5, 18.5)
          ..lineTo(2.5, 18.5)
          ..close()
          ..moveTo(2.5, 15.4)
          ..lineTo(21.3, 15.4)
          ..moveTo(9.3, 10.6)
          ..lineTo(11, 8.9)
          ..moveTo(11.6, 12.6)
          ..lineTo(13.2, 11),
        pen);
  }

  @override
  bool shouldRepaint(_ShoePainter old) => old.color != color;
}
