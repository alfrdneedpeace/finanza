import 'package:flutter/material.dart';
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

/// Detail statistik pengeluaran (dibuka dari Beranda).
class SpendingStatsScreen extends StatefulWidget {
  const SpendingStatsScreen({
    super.key,
    required this.service,
    this.initialPeriod = Period.month,
  });
  final TransactionService service;
  final Period initialPeriod;

  @override
  State<SpendingStatsScreen> createState() => _SpendingStatsScreenState();
}

class _Stats {
  const _Stats(this.cats, this.totals, this.count, this.txs);
  final List<CatTotal> cats;
  final Totals totals;
  final int count;
  final List<Tx> txs;
}

class _SpendingStatsScreenState extends State<SpendingStatsScreen> {
  late Period _period;
  _Stats? _stats;

  @override
  void initState() {
    super.initState();
    _period = widget.initialPeriod;
    widget.service.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.service.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final p = _period;
    final r = rangeFor(p, DateTime.now());
    final s = widget.service;
    final cats = await s.expenseByCategory(r);
    final totals = await s.totals(r);
    final count = await s.count(r);
    final txs = await s.inRange(r);
    if (!mounted || p != _period) return;
    setState(() => _stats = _Stats(cats, totals, count, txs));
  }

  @override
  Widget build(BuildContext context) {
    final st = _stats;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Kembali ke Beranda',
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Statistik Pengeluaran',
            style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        top: false,
        child: st == null ? const SizedBox.shrink() : _content(st),
      ),
    );
  }

  Widget _content(_Stats st) {
    final total = st.cats.fold<int>(0, (sum, c) => sum + c.total);
    final diff = st.totals.income - st.totals.expense;
    final txs = st.txs;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          sliver: SliverToBoxAdapter(
            child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PeriodSelector(
            value: _period,
            onChanged: (p) {
              setState(() => _period = p);
              _load();
            },
          ),
          const SizedBox(height: 24),
          LayoutBuilder(
            builder: (_, c) => Center(
              child: DonutChart(
                  data: st.cats, total: total, size: donutSide(c.maxWidth)),
            ),
          ),
          if (st.cats.isNotEmpty) ...[
            _title('Rincian Kategori'),
            SoftCard(
              child: Column(
                children: [
                  for (final c in st.cats) CategoryRow(data: c, total: total),
                ],
              ),
            ),
          ],
          _title('Ringkasan Transaksi'),
          Row(
            children: [
              Expanded(
                child: SumCard(
                    label: 'Pemasukan',
                    amount: st.totals.income,
                    color: AppTheme.income,
                    icon: Icons.south_west),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SumCard(
                    label: 'Pengeluaran',
                    amount: st.totals.expense,
                    color: AppTheme.expense,
                    icon: Icons.north_east),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _stat('Selisih', rupiah(diff),
                    valueColor: diff < 0 ? AppTheme.expense : null),
              ),
              const SizedBox(width: 12),
              Expanded(child: _stat('Jumlah Transaksi', '${st.count}')),
            ],
          ),
          _title('Riwayat Transaksi'),
          if (txs.isEmpty)
            SoftCard(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text('Belum ada transaksi',
                      style: TextStyle(color: mutedOf(context))),
                ),
              ),
            ),
        ],
      ),
    ),
  ),
  SliverPadding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
    sliver: SliverList(
      delegate: SliverChildBuilderDelegate(
        (_, i) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: SoftCard(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TxTile(tx: txs[i]),
          ),
        ),
        childCount: txs.length,
      ),
    ),
  ),
],
);
  }

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 10),
        child: Text(t,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      );

  Widget _stat(String label, String value, {Color? valueColor}) => SoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: mutedOf(context))),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value,
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: valueColor)),
            ),
          ],
        ),
      );
}
