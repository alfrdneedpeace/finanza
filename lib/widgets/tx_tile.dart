import 'package:flutter/material.dart';
import '../models/categories.dart';
import '../models/transaction.dart';
import '../services/format.dart';
import '../theme/app_theme.dart';
import 'soft_card.dart';

class TxTile extends StatelessWidget {
  const TxTile({super.key, required this.tx});
  final Tx tx;

  @override
  Widget build(BuildContext context) {
    final isIncome = tx.type == TxType.income;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          IconDot(cat: categoryOf(tx.category)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tx.category,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(tanggalPendek(tx.date),
                    style: TextStyle(fontSize: 12, color: mutedOf(context))),
              ],
            ),
          ),
          Text(
            '${isIncome ? '+' : '-'}${rupiah(tx.amount)}',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: isIncome ? AppTheme.income : AppTheme.expense,
            ),
          ),
        ],
      ),
    );
  }
}
