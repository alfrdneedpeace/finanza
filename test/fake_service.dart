import 'package:finanza/models/transaction.dart';
import 'package:finanza/services/period.dart';
import 'package:finanza/services/transaction_service.dart';
import 'package:sqflite/sqflite.dart';

typedef Added = ({
  TxType type,
  int amount,
  String category,
  String? note,
  DateTime date,
});

/// Database palsu: tidak pernah dipakai karena semua method dibaca di-override.
class NoDb implements Database {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

/// Service palsu untuk tes tampilan (tanpa SQLite).
class FakeService extends TransactionService {
  FakeService({
    this.balanceValue = 0,
    this.monthTotals = const (income: 0, expense: 0),
    this.cats = const [],
    this.recentTx = const [],
    this.countValue = 0,
    this.rangeTx = const [],
    this.insufficient = false,
  }) : super(NoDb());

  final int balanceValue;
  final Totals monthTotals;
  final List<CatTotal> cats;
  final List<Tx> recentTx;
  final int countValue;
  final List<Tx> rangeTx;
  final bool insufficient;
  final List<Added> added = [];
  final List<DateRange> ranges = [];

  @override
  Future<int> balance() async => balanceValue;

  @override
  Future<int> add({
    required TxType type,
    required int amount,
    required String category,
    String? note,
    required DateTime date,
  }) async {
    if (insufficient) throw InsufficientBalanceException();
    added.add((
      type: type,
      amount: amount,
      category: category,
      note: note,
      date: date
    ));
    notifyListeners();
    return added.length;
  }

  @override
  Future<List<Tx>> inRange(DateRange r) async => rangeTx;

  @override
  Future<int> count(DateRange r) async => countValue;

  @override
  Future<Totals> totals(DateRange r) async => monthTotals;

  @override
  Future<List<CatTotal>> expenseByCategory(DateRange r) async {
    ranges.add(r);
    return cats;
  }

  @override
  Future<List<Tx>> recent([int limit = 5]) async => recentTx;
}

/// Service di memori: data berubah sungguhan, untuk tes alur form -> Beranda.
class MemoryService extends FakeService {
  final List<Tx> txs = [];
  int _id = 0;

  int get _bal => txs.fold(0, (s, t) => s + t.signedAmount);
  int _sum(TxType t) =>
      txs.where((x) => x.type == t).fold(0, (s, x) => s + x.amount);

  @override
  Future<int> balance() async => _bal;

  @override
  Future<Totals> totals(DateRange r) async =>
      (income: _sum(TxType.income), expense: _sum(TxType.expense));

  @override
  Future<List<CatTotal>> expenseByCategory(DateRange r) async {
    final m = <String, int>{};
    for (final t in txs.where((x) => x.type == TxType.expense)) {
      m[t.category] = (m[t.category] ?? 0) + t.amount;
    }
    final l = [
      for (final e in m.entries) (category: e.key, total: e.value)
    ];
    l.sort((a, b) => b.total.compareTo(a.total));
    return l;
  }

  @override
  Future<List<Tx>> recent([int limit = 5]) async =>
      txs.reversed.take(limit).toList();

  @override
  Future<List<Tx>> inRange(DateRange r) async => txs.reversed.toList();

  @override
  Future<int> count(DateRange r) async => txs.length;

  @override
  Future<int> add({
    required TxType type,
    required int amount,
    required String category,
    String? note,
    required DateTime date,
  }) async {
    final tx = Tx(
      id: ++_id,
      type: type,
      amount: amount,
      category: category,
      note: note,
      date: date,
      createdAt: DateTime.now(),
    );
    if (_bal + tx.signedAmount < 0) throw InsufficientBalanceException();
    txs.add(tx);
    notifyListeners();
    return _id;
  }
}
