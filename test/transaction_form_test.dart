import 'package:finanza/models/transaction.dart';
import 'package:finanza/screens/home_screen.dart';
import 'package:finanza/screens/transaction_form_screen.dart';
import 'package:finanza/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_service.dart';

const income = Key('btn-income');
const expense = Key('btn-expense');

Future<void> openForm(WidgetTester t, FakeService s, Key button) async {
  await t.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: HomeScreen(service: s, onSeeAll: () {})),
  ));
  await t.pumpAndSettle();
  await tapButton(t, button);
}

/// Tombol di Beranda (di bawah layar) -> bawa ke layar dulu, lalu tekan.
Future<void> tapButton(WidgetTester t, Key k) async {
  await t.ensureVisible(find.byKey(k));
  await t.pumpAndSettle();
  await t.tap(find.byKey(k));
  await t.pumpAndSettle();
}

/// Form bisa ter-scroll (mis. setelah pilih kategori): bawa tombol ke layar dulu.
Future<void> tapKeypad(WidgetTester t, Key k) async {
  await t.ensureVisible(find.byKey(k));
  await t.pump();
  await t.tap(find.byKey(k));
  await t.pump();
}

Future<void> typeDigits(WidgetTester t, String digits) async {
  for (final c in digits.split('')) {
    await tapKeypad(t, Key('key-$c'));
  }
}

Future<void> pickCat(WidgetTester t, String name) async {
  final f = find.byKey(Key('cat-$name'));
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pump();
}

Future<void> save(WidgetTester t) async {
  await t.tap(find.byKey(const Key('btn-save')));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('keypad: format Rupiah, hapus, dan batas 12 digit', (t) async {
    await openForm(t, FakeService(), expense);
    await typeDigits(t, '1234');
    expect(find.text('Rp1.234'), findsOneWidget);
    await tapKeypad(t, const Key('key-del'));
    expect(find.text('Rp123'), findsOneWidget);

    await typeDigits(t, '4567890123'); // total 13 digit -> yang ke-13 diabaikan
    expect(find.text('Rp123.456.789.012'), findsOneWidget);
  });

  testWidgets('kategori sesuai jenis transaksi', (t) async {
    await openForm(t, FakeService(), income);
    expect(find.byKey(const Key('cat-Gaji')), findsOneWidget);
    expect(find.byKey(const Key('cat-Rokok')), findsNothing);
    await t.pageBack();
    await t.pumpAndSettle();
    await tapButton(t, expense);
    expect(find.byKey(const Key('cat-Rokok')), findsOneWidget);
    expect(find.byKey(const Key('cat-Gaji')), findsNothing);
  });

  testWidgets('nominal Rp0 ditolak', (t) async {
    final s = FakeService();
    await openForm(t, s, income);
    await pickCat(t, 'Gaji');
    await save(t);
    expect(find.text('Nominal harus lebih dari Rp0.'), findsOneWidget);
    expect(s.added, isEmpty);
  });

  testWidgets('kategori wajib dipilih', (t) async {
    final s = FakeService();
    await openForm(t, s, income);
    await typeDigits(t, '5');
    await save(t);
    expect(find.text('Pilih kategori.'), findsOneWidget);
    expect(s.added, isEmpty);
  });

  testWidgets('simpan pengeluaran: data benar, tanggal default hari ini',
      (t) async {
    final s = FakeService();
    await openForm(t, s, expense);
    await typeDigits(t, '5000');
    await pickCat(t, 'Makan & Minum');
    await t.enterText(find.byKey(const Key('note-field')), 'nasi');
    await save(t);

    final a = s.added.single;
    final now = DateTime.now();
    expect(a.type, TxType.expense);
    expect(a.amount, 5000);
    expect(a.category, 'Makan & Minum');
    expect(a.note, 'nasi');
    expect(a.date, DateTime(now.year, now.month, now.day));
    expect(find.byType(TransactionFormScreen), findsNothing); // kembali ke Beranda
    expect(find.text('Saldo Saat Ini'), findsOneWidget);
  });

  testWidgets('tanggal bisa diubah', (t) async {
    final s = FakeService();
    await openForm(t, s, income);
    await typeDigits(t, '1000');
    await pickCat(t, 'Gaji');
    await t.ensureVisible(find.byKey(const Key('date-card')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('date-card')));
    await t.pumpAndSettle();
    await t.tap(find.text('15'));
    await t.pump();
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    await save(t);

    final now = DateTime.now();
    expect(s.added.single.date, DateTime(now.year, now.month, 15));
  });

  testWidgets('saldo tidak mencukupi: pesan tampil, form tetap terbuka',
      (t) async {
    final s = FakeService(insufficient: true);
    await openForm(t, s, expense);
    await typeDigits(t, '1');
    await pickCat(t, 'Hiburan');
    await save(t);
    expect(find.text('Saldo tidak mencukupi.'), findsOneWidget);
    expect(find.byType(TransactionFormScreen), findsOneWidget);
    expect(s.added, isEmpty);
  });

  testWidgets('Beranda otomatis diperbarui setelah transaksi disimpan',
      (t) async {
    final s = MemoryService();
    await openForm(t, s, income);
    await typeDigits(t, '50000');
    await pickCat(t, 'Gaji');
    await save(t);
    expect(find.text('Rp50.000'), findsWidgets); // saldo
    expect(find.text('+Rp50.000'), findsOneWidget); // transaksi terbaru
    expect(find.text('Belum ada transaksi'), findsNothing);

    // pengeluaran melebihi saldo ditolak, lalu dikoreksi
    await tapButton(t, expense);
    await typeDigits(t, '70000');
    await pickCat(t, 'Hiburan');
    await save(t);
    expect(find.text('Saldo tidak mencukupi.'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tapKeypad(t, const Key('key-del'));
    }
    expect(find.text('Rp70'), findsOneWidget); // nominal benar-benar terkoreksi
    await save(t);
    expect(find.text('-Rp70'), findsOneWidget);
    expect(find.text('Rp49.930'), findsWidgets); // saldo baru
    expect(s.txs.length, 2);
  });
}
