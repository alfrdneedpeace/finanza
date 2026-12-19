import 'dart:io';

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

  // Tutup database tiap tes: database memori dibuang, tes berikut mulai kosong.
  tearDown(() => db.close());

  Future<int> income(int amount, {String date = '2026-12-01'}) => svc.add(
      type: TxType.income,
      amount: amount,
      category: 'Gaji',
      date: DateTime.parse(date));

  Future<int> expense(int amount, {String date = '2026-12-01'}) => svc.add(
      type: TxType.expense,
      amount: amount,
      category: 'Makan & Minum',
      date: DateTime.parse(date));

  test('saldo awal Rp0', () async {
    expect(await svc.balance(), 0);
    expect(await svc.all(), isEmpty);
  });

  test('create + read', () async {
    final id = await svc.add(
        type: TxType.income,
        amount: 1500000,
        category: 'Gaji',
        note: '  bulan ini ',
        date: DateTime(2026, 12, 5));
    final tx = (await svc.get(id))!;
    expect(tx.type, TxType.income);
    expect(tx.amount, 1500000);
    expect(tx.category, 'Gaji');
    expect(tx.note, 'bulan ini');
    expect(tx.date, DateTime(2026, 12, 5));
  });

  test('catatan kosong disimpan sebagai null', () async {
    final id = await svc.add(
        type: TxType.income,
        amount: 1000,
        category: 'Gaji',
        note: '   ',
        date: DateTime(2026, 12, 5));
    expect((await svc.get(id))!.note, isNull);
  });

  test('saldo = pemasukan - pengeluaran', () async {
    await income(100000);
    await expense(30000);
    await expense(20000);
    expect(await svc.balance(), 50000);
  });

  test('nominal besar tetap akurat', () async {
    await income(9000000000000);
    await expense(1);
    expect(await svc.balance(), 8999999999999);
  });

  test('nominal nol / negatif ditolak', () async {
    expect(() => income(0), throwsArgumentError);
    expect(() => income(-5), throwsArgumentError);
  });

  test('pengeluaran melebihi saldo ditolak, data tidak berubah', () async {
    await income(10000);
    await expectLater(expense(10001), throwsA(isA<InsufficientBalanceException>()));
    expect(await svc.balance(), 10000);
    expect((await svc.all()).length, 1);
    await expense(10000); // pas habis: boleh
    expect(await svc.balance(), 0);
  });

  test('update mengubah saldo', () async {
    final inc = await income(100000);
    final exp = await expense(40000);
    await svc.update((await svc.get(exp))!.copyWith(amount: 60000));
    expect(await svc.balance(), 40000);
    await svc.update((await svc.get(inc))!.copyWith(amount: 200000));
    expect(await svc.balance(), 140000);
  });

  test('update yang membuat saldo negatif ditolak, data lama tetap', () async {
    final inc = await income(100000);
    await expense(80000);
    await expectLater(
        svc.update((await svc.get(inc))!.copyWith(amount: 50000)),
        throwsA(isA<InsufficientBalanceException>()));
    expect((await svc.get(inc))!.amount, 100000);
    expect(await svc.balance(), 20000);
  });

  test('update jenis: saldo negatif ditolak, saldo cukup diterima', () async {
    final inc = await income(100000);
    await expectLater(
        svc.update((await svc.get(inc))!.copyWith(type: TxType.expense)),
        throwsA(isA<InsufficientBalanceException>()));
    expect(await svc.balance(), 100000);

    final inc2 = await income(50000);
    await svc.update((await svc.get(inc2))!.copyWith(type: TxType.expense));
    expect(await svc.balance(), 50000);
  });

  test('delete memperbarui saldo', () async {
    await income(100000);
    final exp = await expense(30000);
    await svc.delete(exp);
    expect(await svc.balance(), 100000);
    expect(await svc.get(exp), isNull);
  });

  test('delete pemasukan yang membuat saldo negatif ditolak', () async {
    final inc = await income(100000);
    await expense(30000);
    await expectLater(
        svc.delete(inc), throwsA(isA<InsufficientBalanceException>()));
    expect(await svc.balance(), 70000);
    expect((await svc.all()).length, 2);
  });

  test('delete id yang tidak ada tidak error', () async {
    await svc.delete(999);
  });

  test('urutan: tanggal terbaru dulu, tanggal sama -> yang baru ditambah dulu',
      () async {
    await income(100000, date: '2026-12-01');
    final a = await expense(1000, date: '2026-12-10');
    final b = await expense(2000, date: '2026-12-10');
    await expense(3000, date: '2026-11-30');
    final ids = (await svc.all()).map((t) => t.id).toList();
    expect(ids.sublist(0, 2), [b, a]);
    expect((await svc.all()).last.date, DateTime(2026, 11, 30));
  });

  test('recent() dibatasi lima', () async {
    await income(100000);
    for (var i = 0; i < 7; i++) {
      await expense(1000);
    }
    expect((await svc.recent()).length, 5);
  });

  test('data tetap ada setelah database ditutup lalu dibuka lagi', () async {
    final dir = Directory.systemTemp.createTempSync('finanza_test');
    final path = '${dir.path}/finanza.db';
    try {
      final db1 = await AppDatabase.open(path);
      final s1 = TransactionService(db1);
      await s1.add(
          type: TxType.income,
          amount: 250000,
          category: 'Gaji',
          date: DateTime(2026, 12, 1));
      await db1.close();

      final db2 = await AppDatabase.open(path);
      final s2 = TransactionService(db2);
      expect(await s2.balance(), 250000);
      expect((await s2.all()).length, 1);
      await db2.close();
    } finally {
      dir.deleteSync(recursive: true);
    }
  });
}
