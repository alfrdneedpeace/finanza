import 'package:flutter/material.dart';
import '../models/categories.dart';
import '../models/transaction.dart';
import '../services/format.dart';
import '../services/period.dart';
import '../services/transaction_service.dart';
import '../theme/app_theme.dart';
import '../widgets/category_row.dart';
import '../widgets/donut_chart.dart';
import '../widgets/period_selector.dart';
import '../widgets/soft_card.dart';
import '../widgets/sum_card.dart';
import '../widgets/tx_tile.dart';
import 'spending_stats_screen.dart';
import 'transaction_form_screen.dart';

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

  void _openStats() => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => SpendingStatsScreen(
            service: widget.service, initialPeriod: _period),
      ));

  void _openForm(TxType type) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => TransactionFormScreen(service: widget.service, type: type),
      ));

  @override
  Widget build(BuildContext context) {
    final d = _data;
    if (d == null) return const SizedBox.shrink();
    final muted = mutedOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final diff = d.month.income - d.month.expense;
    final top = d.monthCats.isEmpty ? null : d.monthCats.first;
    final total = d.cats.fold<int>(0, (sum, c) => sum + c.total);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Image.asset(
            'assets/images/finanza_header_logo_${isDark ? 'dark' : 'light'}.png',
            key: const Key('header-logo'),
            height: 40,
            semanticLabel: 'Finanza',
          ),
          const SizedBox(height: 4),
          Text(tanggalIndonesia(d.now), style: TextStyle(color: muted)),
          const SizedBox(height: 16),
          _balanceCard(d.balance),
          _title('Ringkasan Bulan Ini'),
          Row(
            children: [
              Expanded(
                child: SumCard(
                    label: 'Pemasukan',
                    amount: d.month.income,
                    color: AppTheme.income,
                    icon: Icons.south_west),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SumCard(
                    label: 'Pengeluaran',
                    amount: d.month.expense,
                    color: AppTheme.expense,
                    icon: Icons.north_east),
              ),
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
                PeriodSelector(
                  value: _period,
                  onChanged: (p) {
                    setState(() => _period = p);
                    _load();
                  },
                ),
                const SizedBox(height: 16),
                DonutChart(data: d.cats, total: total),
                const SizedBox(height: 12),
                for (final c in d.cats) CategoryRow(data: c, total: total),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    key: const Key('btn-stats'),
                    onPressed: _openStats,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.emerald,
                      side: BorderSide(color: AppTheme.emerald.withAlpha(120)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('Lihat Selengkapnya'),
                  ),
                ),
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
                  AppTheme.income, () => _openForm(TxType.income)),
              const SizedBox(width: 12),
              _actionButton(const Key('btn-expense'), 'Pengeluaran',
                  Icons.remove, AppTheme.expense, () => _openForm(TxType.expense)),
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

  Widget _actionButton(
          Key key, String label, IconData icon, Color color, VoidCallback onTap) =>
      Expanded(
        child: ElevatedButton(
          key: key,
          onPressed: onTap,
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
