import 'package:flutter/material.dart';
import '../models/transaction.dart';
import '../services/format.dart';
import '../services/transaction_service.dart';
import '../widgets/soft_card.dart';
import '../widgets/tx_tile.dart';
import 'transaction_detail_screen.dart';

/// Sisipkan header tanggal (DateTime) di antara transaksi yang sudah terurut.
List<Object> withDateHeaders(List<Tx> txs) {
  final out = <Object>[];
  DateTime? last;
  for (final t in txs) {
    if (last != t.date) {
      out.add(t.date);
      last = t.date;
    }
    out.add(t);
  }
  return out;
}

/// Tab Transaksi: riwayat lengkap, dikelompokkan per tanggal.
class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key, required this.service});
  final TransactionService service;

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  List<Object>? _items;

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
    final txs = await widget.service.all();
    if (!mounted) return;
    setState(() => _items = withDateHeaders(txs));
  }

  void _open(Tx tx) => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) =>
            TransactionDetailScreen(service: widget.service, id: tx.id!),
      ));

  @override
  Widget build(BuildContext context) {
    final items = _items;
    if (items == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Text('Riwayat Transaksi',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
        ),
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Text('Belum ada transaksi',
                      style: TextStyle(color: mutedOf(context))),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  itemCount: items.length,
                  itemBuilder: (_, i) {
                    final item = items[i];
                    if (item is DateTime) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 16, bottom: 8),
                        child: Text(tanggalIndonesia(item),
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: mutedOf(context))),
                      );
                    }
                    final tx = item as Tx;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: SoftCard(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: TxTile(
                            tx: tx, showNote: true, onTap: () => _open(tx)),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
