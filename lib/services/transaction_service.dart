import 'package:sqflite/sqflite.dart';
import '../models/transaction.dart';

class InsufficientBalanceException implements Exception {
  final String message = 'Saldo tidak mencukupi.';
  @override
  String toString() => message;
}

/// CRUD transaksi + aturan saldo. Setiap perubahan berjalan dalam satu
/// transaksi database, sehingga data tidak setengah tersimpan.
class TransactionService {
  TransactionService(this._db);
  final Database _db;

  /// Saldo = total pemasukan - total pengeluaran (selalu dihitung dari data).
  Future<int> balance() => _balance(_db);

  Future<int> add({
    required TxType type,
    required int amount,
    required String category,
    String? note,
    required DateTime date,
  }) {
    _validate(amount, category);
    final tx = Tx(
      type: type,
      amount: amount,
      category: category,
      note: _cleanNote(note),
      date: date,
      createdAt: DateTime.now(),
    );
    return _db.transaction((t) async {
      if (await _balance(t) + tx.signedAmount < 0) {
        throw InsufficientBalanceException();
      }
      return t.insert('transactions', tx.toMap());
    });
  }

  Future<void> update(Tx tx) {
    final id = tx.id;
    if (id == null) throw ArgumentError('Transaksi belum punya id.');
    _validate(tx.amount, tx.category);
    return _db.transaction((t) async {
      final old = await _find(t, id);
      if (old == null) throw StateError('Transaksi tidak ditemukan.');
      if (await _balance(t) - old.signedAmount + tx.signedAmount < 0) {
        throw InsufficientBalanceException();
      }
      await t.update(
        'transactions',
        {...tx.toMap(), 'note': _cleanNote(tx.note)},
        where: 'id = ?',
        whereArgs: [id],
      );
    });
  }

  /// Menghapus pemasukan yang membuat saldo negatif ditolak (saldo tidak
  /// boleh negatif).
  Future<void> delete(int id) {
    return _db.transaction((t) async {
      final old = await _find(t, id);
      if (old == null) return;
      if (await _balance(t) - old.signedAmount < 0) {
        throw InsufficientBalanceException();
      }
      await t.delete('transactions', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<Tx?> get(int id) => _find(_db, id);

  /// Terbaru di atas; tanggal sama -> yang paling baru ditambahkan dulu.
  Future<List<Tx>> all() => _list();

  Future<List<Tx>> recent([int limit = 5]) => _list(limit);

  Future<List<Tx>> _list([int? limit]) async {
    final rows = await _db.query('transactions',
        orderBy: 'date DESC, id DESC', limit: limit);
    return rows.map(Tx.fromMap).toList();
  }

  static Future<int> _balance(DatabaseExecutor e) async {
    final r = await e.rawQuery(
        "SELECT COALESCE(SUM(CASE WHEN type = 'income' THEN amount ELSE -amount END), 0) AS b FROM transactions");
    return (r.first['b'] as num).toInt();
  }

  static Future<Tx?> _find(DatabaseExecutor e, int id) async {
    final r = await e.query('transactions', where: 'id = ?', whereArgs: [id]);
    return r.isEmpty ? null : Tx.fromMap(r.first);
  }

  static void _validate(int amount, String category) {
    if (amount <= 0) throw ArgumentError('Nominal harus lebih besar dari nol.');
    if (category.trim().isEmpty) throw ArgumentError('Kategori wajib diisi.');
  }

  static String? _cleanNote(String? n) =>
      (n == null || n.trim().isEmpty) ? null : n.trim();
}
