import 'dart:convert';
import 'dart:typed_data';

import '../models/transaction.dart';
import 'period.dart';

/// Menyimpan [bytes] ke lokasi pilihan pengguna. Mengembalikan lokasi file,
/// atau null jika dibatalkan. Melempar error jika gagal.
typedef BackupSaver = Future<String?> Function(String fileName, Uint8List bytes);

const backupFormat = 'finanza-backup';
const backupVersion = 1;

/// finanza_backup_YYYY-MM-DD.json (tanggal lokal).
String backupFileName(DateTime now) => 'finanza_backup_${dateKey(now)}.json';

/// Isi file backup. Hanya membaca [txs]; tidak menyentuh database.
///
/// Setiap transaksi memakai nama kolom database yang sama (id, type, amount,
/// category, note, date, created_at) sehingga Restore (Tahap 6.3) dapat
/// memakai `Tx.fromMap` langsung.
String buildBackupJson(List<Tx> txs, DateTime now) {
  final data = <String, Object?>{
    'format': backupFormat,
    'version': backupVersion,
    'app': 'Finanza',
    'exported_at': now.toUtc().toIso8601String(),
    'transaction_count': txs.length,
    'transactions': [
      for (final t in txs) {'id': t.id, ...t.toMap()},
    ],
  };
  return const JsonEncoder.withIndent('  ').convert(data);
}
