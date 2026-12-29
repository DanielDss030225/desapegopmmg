import 'dart:math' as math;

import 'package:flutter/material.dart';

const _ink = Color(0xFF151412);
const _muted = Color(0xFF6B6556);
const _track = Color(0xFFE9E4D6);
const _viewsColor = Color(0xFF2D6FA8);
const _likesColor = Color(0xFFB51F2B);

/// Gráfico de barras com o total de visualizações e de curtidas do anúncio.
/// As duas barras usam a mesma escala: a maior ocupa toda a largura.
class ProductStatsChart extends StatelessWidget {
  const ProductStatsChart(
      {required this.views, required this.likes, super.key});
  final int views, likes;

  @override
  Widget build(BuildContext context) {
    final max = math.max(1, math.max(views, likes));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Desempenho do anúncio',
          style: TextStyle(
              color: _ink, fontSize: 18, fontWeight: FontWeight.w800)),
      const SizedBox(height: 10),
      _bar(Icons.visibility_outlined, _viewsColor, views, max,
          views == 1 ? 'visualização' : 'visualizações'),
      const SizedBox(height: 12),
      _bar(Icons.favorite_outline, _likesColor, likes, max,
          likes == 1 ? 'curtida' : 'curtidas'),
    ]);
  }

  Widget _bar(IconData icon, Color color, int value, int max, String label) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 6),
          Text('$value $label', style: const TextStyle(color: _muted)),
        ]),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: Container(
            height: 10,
            width: double.infinity,
            color: _track,
            alignment: Alignment.centerLeft,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: value / max),
              duration: const Duration(milliseconds: 600),
              curve: Curves.easeOutCubic,
              builder: (_, fraction, __) => FractionallySizedBox(
                key: ValueKey(label),
                widthFactor: fraction,
                heightFactor: 1,
                child: DecoratedBox(
                    decoration: BoxDecoration(
                        color: color, borderRadius: BorderRadius.circular(5))),
              ),
            ),
          ),
        ),
      ]);
}

/// Convite para o dono do anúncio entrar na conta e gerenciá-lo.
class OwnerLoginButton extends StatelessWidget {
  const OwnerLoginButton({required this.onTap, super.key});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
            foregroundColor: _viewsColor,
            side: const BorderSide(color: Color(0xFFCFC8B2)),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16))),
        child: const Row(children: [
          Icon(Icons.manage_accounts_outlined),
          SizedBox(width: 12),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Você é o dono deste anúncio?',
                  style: TextStyle(color: _ink, fontWeight: FontWeight.w700)),
              SizedBox(height: 2),
              Text('Faça login para gerenciá-lo',
                  style: TextStyle(fontSize: 13)),
            ]),
          ),
          Icon(Icons.chevron_right),
        ]),
      );
}
