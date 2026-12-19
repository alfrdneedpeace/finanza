import 'package:flutter/material.dart';
import '../models/categories.dart';
import '../models/transaction.dart';
import '../services/format.dart';
import '../theme/app_theme.dart';
import 'soft_card.dart';

class TxTile extends StatelessWidget {
  const TxTile({super.key, required this.tx, this.onTap, this.showNote = false});
  final Tx tx;
  final VoidCallback? onTap;

  /// true: baris kedua menampilkan catatan (tanggal sudah ada di header grup).
  final bool showNote;

  @override
  Widget build(BuildContext context) {
    final isIncome = tx.type == TxType.income;
    final sub = showNote ? tx.note : tanggalPendek(tx.date);
    final row = Padding(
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
                if (sub != null && sub.isNotEmpty)
                  Text(sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
    return onTap == null ? row : InkWell(onTap: onTap, child: row);
  }
}
