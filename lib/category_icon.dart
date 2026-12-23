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
    // Uma categoria "Armamento" criada com o ícone genérico já ganha a pistola.
    final isGun = iconKey == 'gun' ||
        (!_icons.containsKey(iconKey) &&
            name.trim().toLowerCase().startsWith('armament'));
    if (isGun) {
      // O Flutter não tem ícone de arma; o desenho é mais largo que os demais.
      return FaIcon(FontAwesomeIcons.gun, color: color, size: size * .82);
    }
    return Icon(_icons[iconKey] ?? Icons.category_outlined,
        color: color, size: size);
  }
}
