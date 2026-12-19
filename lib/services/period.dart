enum Period { today, week, month }

class DateRange {
  const DateRange(this.from, this.to);
  final DateTime from;
  final DateTime to;
}

/// Hari Ini = hari ini; Minggu Ini = Senin-Minggu; Bulan Ini = tgl 1-akhir bulan.
DateRange rangeFor(Period p, DateTime now) {
  switch (p) {
    case Period.today:
      final d = DateTime(now.year, now.month, now.day);
      return DateRange(d, d);
    case Period.week:
      final mon = now.day - (now.weekday - 1);
      return DateRange(
          DateTime(now.year, now.month, mon), DateTime(now.year, now.month, mon + 6));
    case Period.month:
      return DateRange(
          DateTime(now.year, now.month, 1), DateTime(now.year, now.month + 1, 0));
  }
}

/// Format tanggal penyimpanan: YYYY-MM-DD.
String dateKey(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';
