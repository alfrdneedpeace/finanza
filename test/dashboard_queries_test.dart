import 'package:finanza/database/app_database.dart';
import 'package:finanza/models/transaction.dart';
import 'package:finanza/services/period.dart';
import 'package:finanza/services/transaction_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Database db;
  late TransactionService svc;

  setUp(() async {
    db = await AppDatabase.open(inMemoryDatabasePath);
    svc = TransactionService(db);
  });

  tearDown(() => db.close());

  Future<int> add(TxType type, int amount, String category, String date) =>
      svc.add(
          type: type,
          amount: amount,
          category: category,
          date: DateTime.parse(date));

  final december = DateRange(DateTime(2026, 12, 1), DateTime(2026, 12, 31));

  test('totals: hanya transaksi dalam rentang (batas inklusif)', () async {
    await add(TxType.income, 100000, 'Gaji', '2026-12-01');
    await add(TxType.income, 50000, 'Bonus', '2026-11-30');
    await add(TxType.expense, 20000, 'Hiburan', '2026-12-10');
    await add(TxType.expense, 5000, 'Hiburan', '2026-12-31');
    await add(TxType.expense, 7000, 'Hiburan', '2027-01-01');
    final t = await svc.totals(december);
    expect(t.income, 100000);
    expect(t.expense, 25000);
  });

  test('totals: data kosong = nol', () async {
    final t = await svc.totals(december);
    expect(t.income, 0);
    expect(t.expense, 0);
  });

  test('expenseByCategory: terbesar dulu, hanya pengeluaran dalam rentang',
      () async {
    await add(TxType.income, 1000000, 'Gaji', '2026-12-01');
    await add(TxType.expense, 30000, 'Makan & Minum', '2026-12-02');
    await add(TxType.expense, 50000, 'Transportasi', '2026-12-03');
    await add(TxType.expense, 40000, 'Makan & Minum', '2026-12-04');
    await add(TxType.expense, 70000, 'Hiburan', '2026-12-05');
    await add(TxType.expense, 99000, 'Belanja', '2026-11-30');
    final r = await svc.expenseByCategory(december);
    expect(r.map((e) => (e.category, e.total)).toList(), [
      ('Hiburan', 70000),
      ('Makan & Minum', 70000),
      ('Transportasi', 50000),
    ]);
  });

  test('expenseByCategory: kosong', () async {
    expect(await svc.expenseByCategory(december), isEmpty);
  });

  test('inRange: hanya dalam rentang, terbaru dulu, tanggal sama -> baru ditambah dulu',
      () async {
    final inc = await add(TxType.income, 100000, 'Gaji', '2026-12-01');
    final a = await add(TxType.expense, 1000, 'Hiburan', '2026-12-10');
    final b = await add(TxType.expense, 2000, 'Hiburan', '2026-12-10');
    final last = await add(TxType.expense, 3000, 'Hiburan', '2026-12-31');
    await add(TxType.expense, 4000, 'Hiburan', '2026-11-30');
    await add(TxType.expense, 5000, 'Hiburan', '2027-01-01');
    final r = await svc.inRange(december);
    expect(r.map((t) => t.id).toList(), [last, b, a, inc]);
    expect(await svc.inRange(DateRange(DateTime(2030), DateTime(2030, 12, 31))),
        isEmpty);
  });

  test('count: semua jenis transaksi dalam rentang', () async {
    expect(await svc.count(december), 0);
    await add(TxType.income, 100000, 'Gaji', '2026-12-01');
    await add(TxType.expense, 1000, 'Hiburan', '2026-12-31');
    await add(TxType.expense, 1000, 'Hiburan', '2027-01-01');
    await add(TxType.income, 1000, 'Gaji', '2026-11-30');
    expect(await svc.count(december), 2);
  });

  test('listener dipanggil saat tambah/ubah/hapus, tidak saat ditolak',
      () async {
    var n = 0;
    svc.addListener(() => n++);
    final id = await add(TxType.income, 1000, 'Gaji', '2026-12-01');
    expect(n, 1);
    await svc.update((await svc.get(id))!.copyWith(amount: 2000));
    expect(n, 2);
    await expectLater(add(TxType.expense, 999999, 'Hiburan', '2026-12-01'),
        throwsA(isA<InsufficientBalanceException>()));
    expect(n, 2);
    await svc.delete(id);
    expect(n, 3);
  });
}
