enum TxType { income, expense }

/// Satu transaksi. Nominal disimpan sebagai bilangan bulat Rupiah (tanpa desimal).
class Tx {
  final int? id;
  final TxType type;
  final int amount;
  final String category;
  final String? note;
  final DateTime date; // hanya tanggal (jam diabaikan)
  final DateTime createdAt;

  const Tx({
    this.id,
    required this.type,
    required this.amount,
    required this.category,
    this.note,
    required this.date,
    required this.createdAt,
  });

  /// Positif untuk pemasukan, negatif untuk pengeluaran.
  int get signedAmount => type == TxType.income ? amount : -amount;

  Tx copyWith({
    TxType? type,
    int? amount,
    String? category,
    String? note,
    DateTime? date,
  }) =>
      Tx(
        id: id,
        type: type ?? this.type,
        amount: amount ?? this.amount,
        category: category ?? this.category,
        note: note ?? this.note,
        date: date ?? this.date,
        createdAt: createdAt,
      );

  Map<String, Object?> toMap() => {
        'type': type.name,
        'amount': amount,
        'category': category,
        'note': note,
        'date': _formatDate(date),
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory Tx.fromMap(Map<String, Object?> m) => Tx(
        id: m['id'] as int,
        type: TxType.values.byName(m['type'] as String),
        amount: m['amount'] as int,
        category: m['category'] as String,
        note: m['note'] as String?,
        date: DateTime.parse(m['date'] as String),
        createdAt:
            DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
      );

  static String _formatDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
