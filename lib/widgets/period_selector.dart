import 'package:flutter/material.dart';
import '../services/period.dart';

class PeriodSelector extends StatelessWidget {
  const PeriodSelector({super.key, required this.value, required this.onChanged});
  final Period value;
  final ValueChanged<Period> onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: SegmentedButton<Period>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: Period.today, label: Text('Hari Ini')),
            ButtonSegment(value: Period.week, label: Text('Minggu Ini')),
            ButtonSegment(value: Period.month, label: Text('Bulan Ini')),
          ],
          selected: {value},
          onSelectionChanged: (s) => onChanged(s.first),
        ),
      );
}
