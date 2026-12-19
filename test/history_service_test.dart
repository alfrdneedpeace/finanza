import 'package:finanza/database/app_database.dart';
import 'package:finanza/models/transaction.dart';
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

  Future<int> add(TxType type, int amount, String date, {String? note}) =>
      svc.add(
          type: type,
          amount: amount,
          category: type == TxType.income ? 'Gaji' : 'Hiburan',
          note: note,
          date: DateTime.parse(date));

  Future<List<int?>> ids() async => (await svc.all()).map((t) => t.id).toList();

  test('riwayat mengikuti edit tanggal, edit gagal, dan hapus', () async {
    final inc = await add(TxType.income, 100000, '2026-12-01', note: 'awal');
    final a = await add(TxType.expense, 1000, '2026-12-05');
    final b = await add(TxType.expense, 2000, '2026-12-10');
    expect(await ids(), [b, a, inc]);

    // ubah tanggal -> urutan berpindah
    await svc.update((await svc.get(a))!.copyWith(date: DateTime(2026, 12, 20)));
    expect(await ids(), [a, b, inc]);

    // edit gagal (saldo negatif) -> data lama utuh
    await expectLater(
        svc.update((await svc.get(inc))!.copyWith(amount: 100, note: 'ubah')),
        throwsA(isA<InsufficientBalanceException>()));
    final kept = (await svc.get(inc))!;
    expect(kept.amount, 100000);
    expect(kept.note, 'awal');
    expect(await svc.balance(), 97000);

    // hapus -> hilang dari riwayat, saldo ikut
    await svc.delete(b);
    expect(await ids(), [a, inc]);
    expect(await svc.balance(), 99000);
  });

  test('catatan dikosongkan saat edit -> disimpan null', () async {
    final id = await add(TxType.income, 1000, '2026-12-01', note: 'x');
    await svc.update((await svc.get(id))!.copyWith(note: ''));
    expect((await svc.get(id))!.note, isNull);
  });
}
