import 'package:finanza/services/format.dart';
import 'package:finanza/services/period.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('rangeFor', () {
    test('hari ini', () {
      final r = rangeFor(Period.today, DateTime(2026, 12, 19, 15, 30));
      expect(r.from, DateTime(2026, 12, 19));
      expect(r.to, DateTime(2026, 12, 19));
    });

    test('minggu: Senin-Minggu, dari hari Sabtu', () {
      final r = rangeFor(Period.week, DateTime(2026, 12, 19));
      expect(r.from, DateTime(2026, 12, 14));
      expect(r.to, DateTime(2026, 12, 20));
    });

    test('minggu: hari Minggu masih minggu yang sama', () {
      final r = rangeFor(Period.week, DateTime(2026, 12, 20));
      expect(r.from, DateTime(2026, 12, 14));
      expect(r.to, DateTime(2026, 12, 20));
    });

    test('minggu: hari Senin adalah awal minggu', () {
      final r = rangeFor(Period.week, DateTime(2026, 12, 14));
      expect(r.from, DateTime(2026, 12, 14));
      expect(r.to, DateTime(2026, 12, 20));
    });

    test('minggu lintas bulan', () {
      final r = rangeFor(Period.week, DateTime(2026, 12, 2));
      expect(r.from, DateTime(2026, 11, 30));
      expect(r.to, DateTime(2026, 12, 6));
    });

    test('bulan: Desember', () {
      final r = rangeFor(Period.month, DateTime(2026, 12, 19));
      expect(r.from, DateTime(2026, 12, 1));
      expect(r.to, DateTime(2026, 12, 31));
    });

    test('bulan: Februari kabisat', () {
      final r = rangeFor(Period.month, DateTime(2028, 2, 10));
      expect(r.from, DateTime(2028, 2, 1));
      expect(r.to, DateTime(2028, 2, 29));
    });
  });

  test('dateKey', () {
    expect(dateKey(DateTime(2026, 1, 5)), '2026-01-05');
  });

  group('format', () {
    test('rupiah', () {
      expect(rupiah(0), 'Rp0');
      expect(rupiah(999), 'Rp999');
      expect(rupiah(1000), 'Rp1.000');
      expect(rupiah(1000000), 'Rp1.000.000');
      expect(rupiah(9000000000000), 'Rp9.000.000.000.000');
      expect(rupiah(-5000), '-Rp5.000');
    });

    test('tanggal', () {
      expect(tanggalIndonesia(DateTime(2026, 12, 19)), 'Sabtu, 19 Desember 2026');
      expect(tanggalPendek(DateTime(2026, 8, 1)), '1 Agu 2026');
    });
  });
}
