import 'package:flutter/material.dart';
import '../models/categories.dart';
import '../services/format.dart';
import '../services/transaction_service.dart';
import 'soft_card.dart';

/// Satu baris rincian kategori: ikon, nama, nominal, persentase (bulat).
class CategoryRow extends StatelessWidget {
  const CategoryRow({super.key, required this.data, required this.total});
  final CatTotal data;
  final int total;

  @override
  Widget build(BuildContext context) {
    final pct = (data.total * 100 / total).round();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          IconDot(cat: categoryOf(data.category), size: 32),
          const SizedBox(width: 10),
          Expanded(child: Text(data.category)),
          Text(rupiah(data.total),
              style: const TextStyle(fontWeight: FontWeight.w600)),
          SizedBox(
            width: 44,
            child: Text('$pct%',
                textAlign: TextAlign.right,
                style: TextStyle(color: mutedOf(context))),
          ),
        ],
      ),
    );
  }
}
