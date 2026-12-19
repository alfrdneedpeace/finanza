import 'package:finanza/models/transaction.dart';
import 'package:finanza/screens/home_screen.dart';
import 'package:finanza/screens/spending_stats_screen.dart';
import 'package:finanza/services/period.dart';
import 'package:finanza/theme/app_theme.dart';
import 'package:finanza/widgets/donut_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_service.dart';

Future<void> pumpStats(WidgetTester t, FakeService s,
    {Period period = Period.month}) async {
  await t.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    home: SpendingStatsScreen(service: s, initialPeriod: period),
  ));
  await t.pumpAndSettle();
}

FakeService withData() => FakeService(
      monthTotals: (income: 1700000, expense: 500000),
      cats: [
        (category: 'Makan & Minum', total: 300000),
        (category: 'Transportasi', total: 200000),
      ],
      countValue: 7,
      rangeTx: [
        Tx(
          id: 2,
          type: TxType.expense,
          amount: 12345,
          category: 'Makan & Minum',
          date: DateTime(2026, 12, 18),
          createdAt: DateTime(2026, 12, 18),
        ),
        Tx(
          id: 1,
          type: TxType.income,
          amount: 54321,
          category: 'Gaji',
          date: DateTime(2026, 12, 17),
          createdAt: DateTime(2026, 12, 17),
        ),
      ],
    );

void main() {
  test('donutSide proporsional dan dibatasi 200-360', () {
    expect(donutSide(320), closeTo(288, 0.001));
    expect(donutSide(100), 200);
    expect(donutSide(2000), 360);
  });

  testWidgets('Beranda: Lihat Selengkapnya membuka statistik, kembali ke Beranda',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: HomeScreen(service: withData(), onSeeAll: () {}),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('btn-stats')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('btn-stats')));
    await tester.pumpAndSettle();
    expect(find.text('Statistik Pengeluaran'), findsOneWidget);

    await tester.tap(find.byTooltip('Kembali ke Beranda'));
    await tester.pumpAndSettle();
    expect(find.text('Statistik Pengeluaran'), findsNothing);
    expect(find.text('Saldo Saat Ini'), findsOneWidget);
  });

  testWidgets('dengan data: donut besar, rincian, ringkasan', (tester) async {
    await pumpStats(tester, withData());
    expect(tester.getSize(find.byType(DonutChart)).width, 360);
    expect(find.text('60%'), findsOneWidget);
    expect(find.text('40%'), findsOneWidget);
    expect(find.text('Rincian Kategori'), findsOneWidget);
    expect(find.text('Ringkasan Transaksi'), findsOneWidget);
    expect(find.text('Rp1.200.000'), findsOneWidget); // selisih
    expect(find.text('7'), findsOneWidget); // jumlah transaksi
    expect(find.text('Rp500.000'), findsWidgets); // total di tengah + kartu
    expect(find.text('Belum ada pengeluaran'), findsNothing);
  });

  testWidgets('riwayat transaksi periode tampil sesuai urutan', (tester) async {
    await pumpStats(tester, withData());
    expect(find.text('Riwayat Transaksi'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('+Rp54.321'), 300,
        scrollable: find.byType(Scrollable).first);
    final newer = tester.getTopLeft(find.text('-Rp12.345')).dy;
    final older = tester.getTopLeft(find.text('+Rp54.321')).dy;
    expect(newer, lessThan(older));
    expect(find.text('Belum ada transaksi'), findsNothing);
  });

  testWidgets('kondisi kosong', (tester) async {
    await pumpStats(tester, FakeService());
    expect(find.text('Belum ada transaksi'), findsOneWidget);
    expect(find.text('Belum ada pengeluaran'), findsOneWidget);
    expect(find.text('Rincian Kategori'), findsNothing);
    expect(find.text('Rp0'), findsWidgets);
  });

  testWidgets('periode awal mengikuti Beranda, bisa diganti', (tester) async {
    final s = withData();
    await pumpStats(tester, s, period: Period.week);
    expect(s.ranges.last.from.weekday, DateTime.monday);
    expect(s.ranges.last.to.weekday, DateTime.sunday);

    await tester.tap(find.text('Hari Ini'));
    await tester.pumpAndSettle();
    expect(s.ranges.last.from, s.ranges.last.to);

    await tester.tap(find.text('Bulan Ini'));
    await tester.pumpAndSettle();
    expect(s.ranges.last.from.day, 1);
  });
}
