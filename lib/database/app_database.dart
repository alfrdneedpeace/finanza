import 'package:sqflite/sqflite.dart';

class AppDatabase {
  static const _version = 1;

  /// Membuka database lokal. [path] hanya diisi saat pengujian.
  static Future<Database> open([String? path]) async {
    final file = path ?? '${await getDatabasesPath()}/finanza.db';
    return openDatabase(file, version: _version, onCreate: _onCreate);
  }

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL CHECK (type IN ('income', 'expense')),
        amount INTEGER NOT NULL CHECK (amount > 0),
        category TEXT NOT NULL,
        note TEXT,
        date TEXT NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
        'CREATE INDEX idx_transactions_date ON transactions (date DESC, id DESC)');
  }
}
