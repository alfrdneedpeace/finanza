import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import '../models/transaction.dart';
import 'period.dart';

typedef Totals = ({int income, int expense});
typedef CatTotal = ({String category, int total});

class InsufficientBalanceException implements Exception {
  final String message = 'Saldo tidak mencukupi.';
  @override
  String toString() => message;
}

/// CRUD transaksi + aturan saldo. Setiap perubahan berjalan dalam satu
/// transaksi database, sehingga data tidak setengah tersimpan.
/// Listener dipanggil setelah add/update/delete berhasil (UI menyegarkan diri).
class TransactionService extends ChangeNotifier {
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
    }).then((id) {
      notifyListeners();
      return id;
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
    }).then((_) => notifyListeners());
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
    }).then((_) => notifyListeners());
  }

  /// Restore: mengganti SELURUH transaksi dengan [txs] (ID dipertahankan) dalam
  /// satu transaksi database. Gagal di tengah jalan -> semua dibatalkan dan
  /// data lama utuh. Saldo hasil restore tidak boleh negatif.
  Future<void> replaceAll(List<Tx> txs) {
    return _db.transaction((t) async {
      final total = txs.fold<int>(0, (s, x) => s + x.signedAmount);
      if (total < 0) throw InsufficientBalanceException();
      await t.delete('transactions');
      final batch = t.batch();
      for (final x in txs) {
        batch.insert('transactions', {'id': x.id, ...x.toMap()});
      }
      await batch.commit(noResult: true);
    }).then((_) => notifyListeners());
  }

  Future<Tx?> get(int id) => _find(_db, id);

  /// Terbaru di atas; tanggal sama -> yang paling baru ditambahkan dulu.
  Future<List<Tx>> all() => _list();

  Future<List<Tx>> recent([int limit = 5]) => _list(limit);

  /// Total pemasukan dan pengeluaran dalam rentang tanggal (inklusif).
  Future<Totals> totals(DateRange r) async {
    final rows = await _db.rawQuery(
        'SELECT type, COALESCE(SUM(amount), 0) AS s FROM transactions '
        'WHERE date BETWEEN ? AND ? GROUP BY type',
        [dateKey(r.from), dateKey(r.to)]);
    var income = 0, expense = 0;
    for (final row in rows) {
      final v = (row['s'] as num).toInt();
      if (row['type'] == 'income') {
        income = v;
      } else {
        expense = v;
      }
    }
    return (income: income, expense: expense);
  }

  /// Semua transaksi dalam rentang tanggal: terbaru dulu, tanggal sama ->
  /// yang paling baru ditambahkan dulu.
  Future<List<Tx>> inRange(DateRange r) async {
    final rows = await _db.query('transactions',
        where: 'date BETWEEN ? AND ?',
        whereArgs: [dateKey(r.from), dateKey(r.to)],
        orderBy: 'date DESC, id DESC');
    return rows.map(Tx.fromMap).toList();
  }

  /// Jumlah transaksi (pemasukan + pengeluaran) dalam rentang tanggal.
  Future<int> count(DateRange r) async {
    final rows = await _db.rawQuery(
        'SELECT COUNT(*) AS c FROM transactions WHERE date BETWEEN ? AND ?',
        [dateKey(r.from), dateKey(r.to)]);
    return (rows.first['c'] as num).toInt();
  }

  /// Pengeluaran per kategori dalam rentang tanggal, terbesar dulu.
  Future<List<CatTotal>> expenseByCategory(DateRange r) async {
    final rows = await _db.rawQuery(
        "SELECT category, SUM(amount) AS s FROM transactions "
        "WHERE type = 'expense' AND date BETWEEN ? AND ? "
        "GROUP BY category ORDER BY s DESC, category ASC",
        [dateKey(r.from), dateKey(r.to)]);
    return [
      for (final row in rows)
        (category: row['category'] as String, total: (row['s'] as num).toInt())
    ];
  }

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
