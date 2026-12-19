import 'package:flutter/material.dart';
import '../models/categories.dart';
import '../models/transaction.dart';
import '../services/format.dart';
import '../services/transaction_service.dart';
import '../theme/app_theme.dart';
import '../widgets/number_pad.dart';
import '../widgets/soft_card.dart';

/// Form tambah pemasukan / pengeluaran.
class TransactionFormScreen extends StatefulWidget {
  const TransactionFormScreen({
    super.key,
    required this.service,
    required this.type,
    this.editing,
  });
  final TransactionService service;
  final TxType type;

  /// Diisi saat mengubah transaksi yang sudah ada.
  final Tx? editing;

  @override
  State<TransactionFormScreen> createState() => _TransactionFormScreenState();
}

class _TransactionFormScreenState extends State<TransactionFormScreen> {
  static const _maxBefore = 99999999999; // nominal maksimal 12 digit
  late int _amount = widget.editing?.amount ?? 0;
  late String? _category = widget.editing?.category;
  String? _error;
  bool _saving = false;
  late final _note = TextEditingController(text: widget.editing?.note ?? '');
  late DateTime _date = widget.editing?.date ?? _today();

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  bool get _isIncome => widget.type == TxType.income;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _digit(int d) {
    if (_amount > _maxBefore) return;
    setState(() {
      _amount = _amount * 10 + d;
      _error = null;
    });
  }

  void _back() => setState(() {
        _amount ~/= 10;
        _error = null;
      });

  void _fail(String m) {
    if (mounted) setState(() => _error = m);
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _date = DateTime(d.year, d.month, d.day));
  }

  Future<void> _save() async {
    if (_saving) return;
    final cat = _category;
    if (_amount <= 0) {
      _fail('Nominal harus lebih dari Rp0.');
      return;
    }
    if (cat == null) {
      _fail('Pilih kategori.');
      return;
    }
    _saving = true;
    try {
      final e = widget.editing;
      if (e == null) {
        await widget.service.add(
          type: widget.type,
          amount: _amount,
          category: cat,
          note: _note.text,
          date: _date,
        );
      } else {
        await widget.service.update(e.copyWith(
          amount: _amount,
          category: cat,
          note: _note.text,
          date: _date,
        ));
      }
      if (mounted) Navigator.of(context).pop();
    } on InsufficientBalanceException catch (e) {
      _fail(e.message);
    } catch (_) {
      _fail('Gagal menyimpan transaksi.');
    } finally {
      _saving = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _isIncome ? AppTheme.income : AppTheme.expense;
    final cats = _isIncome ? incomeCategories : expenseCategories;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
            '${widget.editing == null ? 'Tambah' : 'Ubah'} ${_isIncome ? 'Pemasukan' : 'Pengeluaran'}',
            style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  rupiah(_amount),
                  style: TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w800,
                    color: _amount == 0 ? mutedOf(context) : color,
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 28,
              child: Center(
                child: Text(_error ?? '',
                    style: const TextStyle(color: AppTheme.expense)),
              ),
            ),
            NumberPad(onDigit: _digit, onBackspace: _back),
            const Padding(
              padding: EdgeInsets.only(top: 20, bottom: 10),
              child: Text('Kategori',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: cats.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                mainAxisExtent: 56,
              ),
              itemBuilder: (_, i) => _catTile(cats[i]),
            ),
            const SizedBox(height: 16),
            SoftCard(
              child: TextField(
                key: const Key('note-field'),
                controller: _note,
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  icon: Icon(Icons.notes_outlined),
                  hintText: 'Catatan (opsional)',
                ),
              ),
            ),
            const SizedBox(height: 12),
            InkWell(
              key: const Key('date-card'),
              borderRadius: BorderRadius.circular(20),
              onTap: _pickDate,
              child: SoftCard(
                child: Row(
                  children: [
                    const Icon(Icons.calendar_today_outlined),
                    const SizedBox(width: 12),
                    Expanded(child: Text(tanggalIndonesia(_date))),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              key: const Key('btn-save'),
              onPressed: _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
              child: const Text('Simpan',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _catTile(Cat c) {
    final selected = _category == c.name;
    return Material(
      color: selected ? AppTheme.emerald.withAlpha(36) : cardColorOf(context),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: Key('cat-${c.name}'),
        borderRadius: BorderRadius.circular(16),
        onTap: () => setState(() {
          _category = c.name;
          _error = null;
        }),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? AppTheme.emerald : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              IconDot(cat: c, size: 32),
              const SizedBox(width: 8),
              Expanded(
                child: Text(c.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
