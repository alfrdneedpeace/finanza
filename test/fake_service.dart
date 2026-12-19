import 'package:finanza/models/transaction.dart';
import 'package:finanza/services/period.dart';
import 'package:finanza/services/transaction_service.dart';
import 'package:sqflite/sqflite.dart';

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
  }) : super(NoDb());

  final int balanceValue;
  final Totals monthTotals;
  final List<CatTotal> cats;
  final List<Tx> recentTx;
  final int countValue;
  final List<Tx> rangeTx;
  final List<DateRange> ranges = [];

  @override
  Future<int> balance() async => balanceValue;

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
