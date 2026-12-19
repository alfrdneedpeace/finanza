import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/categories.dart';
import '../services/format.dart';
import '../services/transaction_service.dart';
import 'soft_card.dart';

/// Donut chart pengeluaran per kategori. [total] = jumlah semua [data].
class DonutChart extends StatelessWidget {
  const DonutChart({super.key, required this.data, required this.total});
  final List<CatTotal> data;
  final int total;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 200,
      height: 200,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(200, 200),
            painter: _DonutPainter(
              fractions: [for (final d in data) d.total / total],
              colors: [for (final d in data) categoryOf(d.category).color],
              emptyColor: Colors.grey.withAlpha(80),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 44),
            child: data.isEmpty
                ? Text('Belum ada pengeluaran',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: mutedOf(context)))
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(rupiah(total),
                            style: const TextStyle(
                                fontSize: 18, fontWeight: FontWeight.w700)),
                      ),
                      Text('Total',
                          style: TextStyle(
                              fontSize: 12, color: mutedOf(context))),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({
    required this.fractions,
    required this.colors,
    required this.emptyColor,
  });
  final List<double> fractions;
  final List<Color> colors;
  final Color emptyColor;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 26.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    if (fractions.isEmpty) {
      paint.color = emptyColor;
      canvas.drawArc(rect, 0, 2 * math.pi, false, paint);
      return;
    }
    final gap = fractions.length > 1 ? 0.04 : 0.0;
    var start = -math.pi / 2;
    for (var i = 0; i < fractions.length; i++) {
      final sweep = fractions[i] * 2 * math.pi;
      paint.color = colors[i];
      canvas.drawArc(rect, start, math.max(sweep - gap, 0.001), false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) => true;
}
