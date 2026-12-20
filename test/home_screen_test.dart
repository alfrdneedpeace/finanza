import 'package:finanza/models/transaction.dart';
import 'package:finanza/screens/home_screen.dart';
import 'package:finanza/screens/transaction_form_screen.dart';
import 'package:finanza/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_service.dart';

Future<void> pumpHome(WidgetTester t, FakeService s, {VoidCallback? onSeeAll}) async {
  await t.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(
      body: HomeScreen(service: s, onSeeAll: onSeeAll ?? () {}),
    ),
  ));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('kondisi kosong', (tester) async {
    await pumpHome(tester, FakeService());
    expect(find.byKey(const Key('header-logo')), findsOneWidget); // logo Finanza di header
    expect(find.text('Saldo Saat Ini'), findsOneWidget);
    expect(find.text('Rp0'), findsWidgets);
    expect(find.text('Belum ada pengeluaran'), findsOneWidget);
    expect(find.text('Belum ada transaksi'), findsOneWidget);
  });

  testWidgets('dengan data: saldo, persentase, transaksi terbaru', (tester) async {
    final s = FakeService(
      balanceValue: 1000000,
      monthTotals: (income: 1700000, expense: 500000),
      cats: [
        (category: 'Makan & Minum', total: 300000),
        (category: 'Transportasi', total: 200000),
      ],
      recentTx: [
        Tx(
          id: 1,
          type: TxType.expense,
          amount: 12345,
          category: 'Makan & Minum',
          date: DateTime(2026, 12, 18),
          createdAt: DateTime(2026, 12, 18),
        ),
        Tx(
          id: 2,
          type: TxType.income,
          amount: 54321,
          category: 'Gaji',
          date: DateTime(2026, 12, 17),
          createdAt: DateTime(2026, 12, 17),
        ),
      ],
    );
    await pumpHome(tester, s);
    expect(find.text('Rp1.000.000'), findsOneWidget); // saldo
    expect(find.text('Rp1.200.000'), findsOneWidget); // selisih
    expect(find.text('60%'), findsOneWidget);
    expect(find.text('40%'), findsOneWidget);
    expect(find.text('-Rp12.345'), findsOneWidget);
    expect(find.text('+Rp54.321'), findsOneWidget);
    expect(find.text('Belum ada pengeluaran'), findsNothing);
    expect(find.text('Belum ada transaksi'), findsNothing);
  });

  testWidgets('ganti periode memuat rentang minggu (Senin-Minggu)', (tester) async {
    final s = FakeService();
    await pumpHome(tester, s);
    final before = s.ranges.length;
    // Logo header membuat pemilih periode berada di bawah layar uji: bawa ke layar dulu.
    await tester.ensureVisible(find.text('Minggu Ini'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Minggu Ini'));
    await tester.pumpAndSettle();
    expect(s.ranges.length, greaterThan(before)); // tap benar-benar memuat ulang
    expect(s.ranges.last.from.weekday, DateTime.monday);
    expect(s.ranges.last.to.weekday, DateTime.sunday);
  });

  testWidgets('tombol Pemasukan/Pengeluaran membuka form sesuai jenis',
      (tester) async {
    await pumpHome(tester, FakeService());
    for (final (key, title) in const [
      (Key('btn-income'), 'Tambah Pemasukan'),
      (Key('btn-expense'), 'Tambah Pengeluaran'),
    ]) {
      await tester.ensureVisible(find.byKey(key));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(key));
      await tester.pumpAndSettle();
      expect(find.byType(TransactionFormScreen), findsOneWidget);
      expect(find.text(title), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(TransactionFormScreen), findsNothing);
    }
  });

  testWidgets('Lihat Semua memanggil onSeeAll', (tester) async {
    var called = false;
    await pumpHome(tester, FakeService(), onSeeAll: () => called = true);
    await tester.ensureVisible(find.text('Lihat Semua'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lihat Semua'));
    expect(called, isTrue);
  });
}
