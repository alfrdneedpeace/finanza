import 'package:flutter/material.dart';
import '../models/categories.dart';
import '../models/transaction.dart';
import '../services/format.dart';
import '../services/period.dart';
import '../services/transaction_service.dart';
import '../theme/app_theme.dart';
import '../widgets/donut_chart.dart';
import '../widgets/soft_card.dart';
import '../widgets/tx_tile.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.service, required this.onSeeAll});
  final TransactionService service;
  final VoidCallback onSeeAll;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _Data {
  const _Data(this.now, this.balance, this.month, this.monthCats, this.cats,
      this.recent);
  final DateTime now;
  final int balance;
  final Totals month;
  final List<CatTotal> monthCats;
  final List<CatTotal> cats;
  final List<Tx> recent;
}

class _HomeScreenState extends State<HomeScreen> {
  Period _period = Period.month;
  _Data? _data;

  @override
  void initState() {
    super.initState();
    widget.service.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.service.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final s = widget.service;
    final now = DateTime.now();
    final month = rangeFor(Period.month, now);
    final balance = await s.balance();
    final totals = await s.totals(month);
    final monthCats = await s.expenseByCategory(month);
    final cats = _period == Period.month
        ? monthCats
        : await s.expenseByCategory(rangeFor(_period, now));
    final recent = await s.recent();
    if (!mounted) return;
    setState(() => _data = _Data(now, balance, totals, monthCats, cats, recent));
  }

  void _soon() => ScaffoldMessenger.of(context)
      .showSnackBar(const SnackBar(content: Text('Segera hadir')));

  @override
  Widget build(BuildContext context) {
    final d = _data;
    if (d == null) return const SizedBox.shrink();
    final muted = mutedOf(context);
    final diff = d.month.income - d.month.expense;
    final top = d.monthCats.isEmpty ? null : d.monthCats.first;
    final total = d.cats.fold<int>(0, (sum, c) => sum + c.total);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Finanza',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(tanggalIndonesia(d.now), style: TextStyle(color: muted)),
          const SizedBox(height: 16),
          _balanceCard(d.balance),
          _title('Ringkasan Bulan Ini'),
          Row(
            children: [
              _sumCard('Pemasukan', d.month.income, AppTheme.income,
                  Icons.south_west),
              const SizedBox(width: 12),
              _sumCard('Pengeluaran', d.month.expense, AppTheme.expense,
                  Icons.north_east),
            ],
          ),
          const SizedBox(height: 12),
          SoftCard(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Selisih bulan ini', style: TextStyle(color: muted)),
                Text(rupiah(diff),
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: diff < 0 ? AppTheme.expense : null)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _topCategory(top),
          _title('Pengeluaran per Kategori'),
          SoftCard(
            child: Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<Period>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: Period.today, label: Text('Hari Ini')),
                      ButtonSegment(value: Period.week, label: Text('Minggu Ini')),
                      ButtonSegment(value: Period.month, label: Text('Bulan Ini')),
                    ],
                    selected: {_period},
                    onSelectionChanged: (s) {
                      setState(() => _period = s.first);
                      _load();
                    },
                  ),
                ),
                const SizedBox(height: 16),
                DonutChart(data: d.cats, total: total),
                const SizedBox(height: 12),
                for (final c in d.cats) _catRow(c, total),
              ],
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _title('Transaksi Terbaru'),
              TextButton(
                  onPressed: widget.onSeeAll, child: const Text('Lihat Semua')),
            ],
          ),
          SoftCard(
            child: d.recent.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text('Belum ada transaksi',
                          style: TextStyle(color: muted)),
                    ),
                  )
                : Column(children: [for (final t in d.recent) TxTile(tx: t)]),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              _actionButton(const Key('btn-income'), 'Pemasukan', Icons.add,
                  AppTheme.income),
              const SizedBox(width: 12),
              _actionButton(const Key('btn-expense'), 'Pengeluaran',
                  Icons.remove, AppTheme.expense),
            ],
          ),
        ],
      ),
    );
  }

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 10),
        child: Text(t,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      );

  Widget _balanceCard(int balance) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppTheme.emerald,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.account_balance_wallet_outlined,
                    color: Colors.white, size: 18),
                SizedBox(width: 8),
                Text('Saldo Saat Ini', style: TextStyle(color: Colors.white70)),
              ],
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(rupiah(balance),
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      );

  Widget _sumCard(String label, int amount, Color color, IconData icon) =>
      Expanded(
        child: SoftCard(
          color: color.withAlpha(31),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: color, size: 18),
                  const SizedBox(width: 6),
                  Text(label,
                      style: TextStyle(
                          color: color, fontWeight: FontWeight.w600)),
                ],
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(rupiah(amount),
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
      );

  Widget _topCategory(CatTotal? top) {
    final cat = top == null
        ? const Cat('', Icons.pie_chart_outline, Color(0xFF94A3B8))
        : categoryOf(top.category);
    return SoftCard(
      child: Row(
        children: [
          IconDot(cat: cat),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Pengeluaran terbesar bulan ini',
                    style: TextStyle(fontSize: 12, color: mutedOf(context))),
                Text(top?.category ?? '-',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          if (top != null)
            Text(rupiah(top.total),
                style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _catRow(CatTotal c, int total) {
    final pct = (c.total * 100 / total).round();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          IconDot(cat: categoryOf(c.category), size: 32),
          const SizedBox(width: 10),
          Expanded(child: Text(c.category)),
          Text(rupiah(c.total),
              style: const TextStyle(fontWeight: FontWeight.w600)),
          SizedBox(
            width: 44,
            child: Text('$pct%',
                textAlign: TextAlign.right,
                style: TextStyle(color: mutedOf(context))),
          ),
        ],
      ),
    );
  }

  Widget _actionButton(Key key, String label, IconData icon, Color color) =>
      Expanded(
        child: ElevatedButton(
          key: key,
          onPressed: _soon,
          style: ElevatedButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20),
              const SizedBox(width: 6),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      );
}
