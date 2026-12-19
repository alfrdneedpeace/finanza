import 'package:finanza/main.dart';
import 'package:finanza/models/transaction.dart';
import 'package:finanza/screens/transaction_detail_screen.dart';
import 'package:finanza/screens/transaction_form_screen.dart';
import 'package:finanza/screens/transactions_screen.dart';
import 'package:finanza/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_service.dart';

Tx tx(int id, String date, {TxType type = TxType.expense}) => Tx(
      id: id,
      type: type,
      amount: 1000,
      category: 'Hiburan',
      date: DateTime.parse(date),
      createdAt: DateTime(2026, 12, 18),
    );

/// 100.000 pemasukan (1 Des), 5.000 + 2.000 pengeluaran (10 Des).
MemoryService seeded() => MemoryService()
  ..seed(TxType.income, 100000, 'Gaji', DateTime(2026, 12, 1), note: 'bulan ini')
  ..seed(TxType.expense, 5000, 'Makan & Minum', DateTime(2026, 12, 10),
      note: 'nasi')
  ..seed(TxType.expense, 2000, 'Hiburan', DateTime(2026, 12, 10));

Future<void> pumpList(WidgetTester t, MemoryService s) async {
  await t.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: TransactionsScreen(service: s)),
  ));
  await t.pumpAndSettle();
}

Future<void> tapKeypad(WidgetTester t, Key k) async {
  await t.ensureVisible(find.byKey(k));
  await t.pump();
  await t.tap(find.byKey(k));
  await t.pump();
}

Future<void> openDetail(WidgetTester t, String amountText) async {
  await t.tap(find.text(amountText));
  await t.pumpAndSettle();
  expect(find.byType(TransactionDetailScreen), findsOneWidget);
}

Future<void> tapKey(WidgetTester t, Key k) async {
  await t.ensureVisible(find.byKey(k));
  await t.pumpAndSettle();
  await t.tap(find.byKey(k));
  await t.pumpAndSettle();
}

void main() {
  test('withDateHeaders: header per tanggal, urutan tetap', () {
    final a = tx(3, '2026-12-10');
    final b = tx(2, '2026-12-10');
    final c = tx(1, '2026-12-09');
    expect(withDateHeaders([a, b, c]),
        [DateTime(2026, 12, 10), a, b, DateTime(2026, 12, 9), c]);
    expect(withDateHeaders([]), isEmpty);
  });

  testWidgets('kosong', (t) async {
    await pumpList(t, MemoryService());
    expect(find.text('Belum ada transaksi'), findsOneWidget);
  });

  testWidgets('dikelompokkan per tanggal, terbaru dulu, ada catatan', (t) async {
    await pumpList(t, seeded());
    expect(find.text('Riwayat Transaksi'), findsOneWidget);
    expect(find.text('Kamis, 10 Desember 2026'), findsOneWidget);
    expect(find.text('Selasa, 1 Desember 2026'), findsOneWidget);
    expect(find.text('nasi'), findsOneWidget);
    expect(find.text('bulan ini'), findsOneWidget);
    expect(find.text('-Rp5.000'), findsOneWidget);
    expect(find.text('+Rp100.000'), findsOneWidget);

    double y(String s) => t.getTopLeft(find.text(s)).dy;
    expect(y('Kamis, 10 Desember 2026'), lessThan(y('Selasa, 1 Desember 2026')));
    // tanggal sama: yang paling baru ditambahkan (Hiburan, id 3) di atas
    expect(y('-Rp2.000'), lessThan(y('-Rp5.000')));
  });

  testWidgets('ketuk transaksi -> detail lengkap', (t) async {
    await pumpList(t, seeded());
    await openDetail(t, '-Rp5.000');
    expect(find.text('Rp5.000'), findsOneWidget);
    expect(find.text('Pengeluaran'), findsOneWidget);
    expect(find.text('Makan & Minum'), findsOneWidget);
    expect(find.text('Kamis, 10 Desember 2026'), findsOneWidget);
    expect(find.text('nasi'), findsOneWidget);
    expect(find.text('18 Des 2026, 09:05'), findsOneWidget);
    expect(find.byKey(const Key('btn-edit')), findsOneWidget);
    expect(find.byKey(const Key('btn-delete')), findsOneWidget);
  });

  testWidgets('hapus: batal tidak menghapus, konfirmasi menghapus', (t) async {
    final s = seeded();
    await pumpList(t, s);
    await openDetail(t, '-Rp5.000');

    await tapKey(t, const Key('btn-delete'));
    expect(find.text('Hapus transaksi?'), findsOneWidget);
    await tapKey(t, const Key('cancel-delete'));
    expect(s.txs.length, 3);
    expect(find.byType(TransactionDetailScreen), findsOneWidget);

    await tapKey(t, const Key('btn-delete'));
    await tapKey(t, const Key('confirm-delete'));
    expect(s.txs.length, 2);
    expect(find.byType(TransactionDetailScreen), findsNothing);
    expect(find.text('-Rp5.000'), findsNothing); // riwayat ikut diperbarui
  });

  testWidgets('hapus pemasukan yang membuat saldo negatif ditolak', (t) async {
    final s = seeded();
    await pumpList(t, s);
    await openDetail(t, '+Rp100.000');
    await tapKey(t, const Key('btn-delete'));
    await tapKey(t, const Key('confirm-delete'));
    expect(find.text('Tidak dapat dihapus: saldo akan menjadi negatif.'),
        findsOneWidget);
    expect(s.txs.length, 3);
    expect(find.byType(TransactionDetailScreen), findsOneWidget);
  });

  testWidgets('edit: form terisi, simpan memperbarui detail dan riwayat',
      (t) async {
    final s = seeded();
    await pumpList(t, s);
    await openDetail(t, '-Rp5.000');
    await tapKey(t, const Key('btn-edit'));
    expect(find.byType(TransactionFormScreen), findsOneWidget);
    expect(find.text('Ubah Pengeluaran'), findsOneWidget);
    expect(find.text('Rp5.000'), findsOneWidget); // nominal terisi

    for (var i = 0; i < 4; i++) {
      await tapKeypad(t, const Key('key-del'));
    }
    for (final d in '8000'.split('')) {
      await tapKeypad(t, Key('key-$d'));
    }
    await tapKey(t, const Key('cat-Belanja'));
    await t.enterText(find.byKey(const Key('note-field')), 'diubah');
    await tapKey(t, const Key('btn-save'));

    // kembali ke detail yang sudah diperbarui
    expect(find.byType(TransactionFormScreen), findsNothing);
    expect(find.text('Rp8.000'), findsOneWidget);
    expect(find.text('Belanja'), findsOneWidget);
    expect(find.text('diubah'), findsOneWidget);
    final edited = s.txs.firstWhere((x) => x.id == 2);
    expect(edited.amount, 8000);
    expect(edited.category, 'Belanja');
    expect(edited.note, 'diubah');
    expect(edited.createdAt, DateTime(2026, 12, 18, 9, 5)); // tidak berubah

    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('-Rp8.000'), findsOneWidget);
    expect(find.text('-Rp5.000'), findsNothing);
  });

  testWidgets('edit yang membuat saldo negatif ditolak, data lama utuh',
      (t) async {
    final s = seeded(); // saldo 93.000
    await pumpList(t, s);
    await openDetail(t, '+Rp100.000');
    await tapKey(t, const Key('btn-edit'));
    for (var i = 0; i < 6; i++) {
      await tapKeypad(t, const Key('key-del'));
    }
    await tapKeypad(t, const Key('key-5')); // 100.000 -> 5 (< total pengeluaran)
    await tapKey(t, const Key('btn-save'));

    expect(find.text('Saldo tidak mencukupi.'), findsOneWidget);
    expect(find.byType(TransactionFormScreen), findsOneWidget);
    expect(s.txs.first.amount, 100000);
  });

  testWidgets('hapus di Transaksi memperbarui saldo di Beranda', (t) async {
    final s = seeded(); // saldo 93.000
    await t.pumpWidget(FinanzaApp(service: s));
    await t.pumpAndSettle();
    expect(find.text('Rp93.000'), findsWidgets);

    await t.tap(find.text('Transaksi')); // tab navigasi
    await t.pumpAndSettle();
    await openDetail(t, '-Rp5.000');
    await tapKey(t, const Key('btn-delete'));
    await tapKey(t, const Key('confirm-delete'));

    await t.tap(find.text('Beranda'));
    await t.pumpAndSettle();
    expect(find.text('Rp93.000'), findsNothing);
    expect(find.text('Rp98.000'), findsWidgets);
  });
}
