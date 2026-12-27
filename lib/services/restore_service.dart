import 'dart:convert';
import 'dart:typed_data';

import '../models/transaction.dart';
import 'backup_service.dart';

/// Mengambil isi file backup dari pengguna; null = dibatalkan.
typedef RestorePicker = Future<Uint8List?> Function();

/// File backup tidak valid. [message] aman ditampilkan ke pengguna.
class BackupFormatException implements Exception {
  const BackupFormatException(this.message);
  final String message;
  @override
  String toString() => message;
}

class BackupData {
  const BackupData(this.exportedAt, this.version, this.transactions);
  final DateTime exportedAt;
  final int version;
  final List<Tx> transactions;
}

const _maxAmount = 999999999999;
final _dateRe = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// Memvalidasi SELURUH isi backup sebelum ada data yang disentuh.
/// Mendukung backup manual maupun otomatis (format Stage 6.2).
BackupData parseBackup(String source) {
  final Object? raw;
  try {
    raw = jsonDecode(source);
  } on FormatException {
    throw const BackupFormatException('bukan file JSON yang valid.');
  }
  if (raw is! Map<String, dynamic>) {
    throw const BackupFormatException('struktur file tidak dikenali.');
  }
  if (raw['format'] != backupFormat) {
    throw const BackupFormatException('ini bukan file backup Finanza.');
  }
  final version = raw['version'];
  if (version is! int) {
    throw const BackupFormatException('versi format tidak ditemukan.');
  }
  if (version != backupVersion) {
    throw BackupFormatException(
        'versi format $version tidak didukung (didukung: $backupVersion).');
  }
  final exported = raw['exported_at'];
  final exportedAt = exported is String ? DateTime.tryParse(exported) : null;
  if (exportedAt == null) {
    throw const BackupFormatException('tanggal backup tidak valid.');
  }
  final list = raw['transactions'];
  if (list is! List) {
    throw const BackupFormatException('daftar transaksi tidak ditemukan.');
  }
  final count = raw['transaction_count'];
  if (count != null && count != list.length) {
    throw const BackupFormatException(
        'jumlah transaksi tidak cocok dengan isi file.');
  }

  final ids = <int>{};
  final txs = <Tx>[];
  var balance = 0;
  for (var i = 0; i < list.length; i++) {
    final tx = _parseTx(list[i], i + 1, ids);
    txs.add(tx);
    balance += tx.signedAmount;
  }
  if (balance < 0) {
    throw const BackupFormatException(
        'total pengeluaran melebihi pemasukan (saldo negatif).');
  }
  return BackupData(exportedAt.toLocal(), version, txs);
}

Tx _parseTx(Object? e, int n, Set<int> ids) {
  BackupFormatException bad(String why) =>
      BackupFormatException('transaksi #$n tidak valid: $why.');
  if (e is! Map<String, dynamic>) throw bad('format salah');

  final id = e['id'];
  if (id is! int || id <= 0) throw bad('ID harus bilangan bulat positif');
  if (!ids.add(id)) throw bad('ID $id ganda');

  final type = switch (e['type']) {
    'income' => TxType.income,
    'expense' => TxType.expense,
    _ => throw bad('jenis harus income atau expense'),
  };

  final amount = e['amount'];
  if (amount is! int || amount <= 0 || amount > _maxAmount) {
    throw bad('nominal harus bilangan bulat 1 sampai $_maxAmount');
  }

  final category = e['category'];
  if (category is! String || category.trim().isEmpty) {
    throw bad('kategori kosong');
  }

  final note = e['note'];
  if (note != null && note is! String) throw bad('catatan harus teks');

  final date = e['date'];
  if (date is! String || !_dateRe.hasMatch(date)) {
    throw bad('tanggal harus YYYY-MM-DD');
  }
  final d = DateTime.parse(date);
  final y = int.parse(date.substring(0, 4));
  final m = int.parse(date.substring(5, 7));
  final day = int.parse(date.substring(8, 10));
  if (d.year != y || d.month != m || d.day != day) {
    throw bad('tanggal $date tidak ada di kalender');
  }

  final created = e['created_at'];
  if (created is! int || created < 0 || created > 8640000000000000) {
    throw bad('waktu pembuatan tidak valid');
  }

  return Tx(
    id: id,
    type: type,
    amount: amount,
    category: category.trim(),
    note: note as String?,
    date: d,
    createdAt: DateTime.fromMillisecondsSinceEpoch(created),
  );
}
