import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/categories.dart';
import '../services/format.dart';
import '../services/transaction_service.dart';
import 'soft_card.dart';

/// Donut chart pengeluaran per kategori. [total] = jumlah semua [data].
class DonutChart extends StatelessWidget {
  const DonutChart({
    super.key,
    required this.data,
    required this.total,
    this.size = 200,
  });
  final List<CatTotal> data;
  final int total;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: _DonutPainter(
              fractions: [for (final d in data) d.total / total],
              colors: [for (final d in data) categoryOf(d.category).color],
              emptyColor: Colors.grey.withAlpha(80),
              stroke: size * 0.13,
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: size * 0.22),
            child: data.isEmpty
                ? Text('Belum ada pengeluaran',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: size * 0.07, color: mutedOf(context)))
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(rupiah(total),
                            style: TextStyle(
                                fontSize: size * 0.09,
                                fontWeight: FontWeight.w700)),
                      ),
                      Text('Total',
                          style: TextStyle(
                              fontSize: size * 0.06, color: mutedOf(context))),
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
    required this.stroke,
  });
  final List<double> fractions;
  final List<Color> colors;
  final Color emptyColor;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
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

/// Sisi donut besar: 90% lebar tersedia, dibatasi 200-360 agar tetap proporsional.
double donutSide(double maxWidth) =>
    (maxWidth * 0.9).clamp(200.0, 360.0).toDouble();
