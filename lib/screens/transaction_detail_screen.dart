import 'package:flutter/material.dart';
import '../models/categories.dart';
import '../models/transaction.dart';
import '../services/format.dart';
import '../services/transaction_service.dart';
import '../theme/app_theme.dart';
import '../widgets/soft_card.dart';
import 'transaction_form_screen.dart';

/// Detail satu transaksi + Edit dan Hapus.
class TransactionDetailScreen extends StatefulWidget {
  const TransactionDetailScreen({
    super.key,
    required this.service,
    required this.id,
  });
  final TransactionService service;
  final int id;

  @override
  State<TransactionDetailScreen> createState() =>
      _TransactionDetailScreenState();
}

class _TransactionDetailScreenState extends State<TransactionDetailScreen> {
  Tx? _tx;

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
    final t = await widget.service.get(widget.id);
    if (!mounted || t == null) return; // setelah dihapus, layar ditutup oleh _delete
    setState(() => _tx = t);
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus transaksi?'),
        content: const Text('Transaksi ini akan dihapus permanen.'),
        actions: [
          TextButton(
            key: const Key('cancel-delete'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            key: const Key('confirm-delete'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus',
                style: TextStyle(color: AppTheme.expense)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.service.delete(widget.id);
      if (mounted) Navigator.of(context).pop();
    } on InsufficientBalanceException {
      if (mounted) _snack('Tidak dapat dihapus: saldo akan menjadi negatif.');
    } catch (_) {
      if (mounted) _snack('Gagal menghapus transaksi.');
    }
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final tx = _tx;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text('Detail Transaksi',
            style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: tx == null
          ? const SizedBox.shrink()
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                children: [
                  _header(tx),
                  const SizedBox(height: 16),
                  SoftCard(
                    child: Column(
                      children: [
                        _row('Kategori', tx.category),
                        _row('Tanggal', tanggalIndonesia(tx.date)),
                        _row('Catatan', tx.note ?? '-'),
                        _row('Dicatat',
                            '${tanggalPendek(tx.createdAt)}, ${_two(tx.createdAt.hour)}:${_two(tx.createdAt.minute)}'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
      bottomNavigationBar: tx == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        key: const Key('btn-edit'),
                        onPressed: () => Navigator.of(context)
                            .push(MaterialPageRoute<void>(
                          builder: (_) => TransactionFormScreen(
                              service: widget.service,
                              type: tx.type,
                              editing: tx),
                        )),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.emerald,
                          side: BorderSide(
                              color: AppTheme.emerald.withAlpha(120)),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                        ),
                        child: const Text('Edit'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        key: const Key('btn-delete'),
                        onPressed: _delete,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.expense,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                        ),
                        child: const Text('Hapus'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _header(Tx tx) {
    final isIncome = tx.type == TxType.income;
    return SoftCard(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      child: Column(
        children: [
          IconDot(cat: categoryOf(tx.category), size: 56),
          const SizedBox(height: 12),
          Text(isIncome ? 'Pemasukan' : 'Pengeluaran',
              style: TextStyle(color: mutedOf(context))),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(rupiah(tx.amount),
                style: TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.w800,
                    color: isIncome ? AppTheme.income : AppTheme.expense)),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(color: mutedOf(context))),
            const SizedBox(width: 16),
            Expanded(
              child: Text(value,
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
}
