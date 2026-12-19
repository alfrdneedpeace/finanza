import 'package:flutter/material.dart';
import 'soft_card.dart';

/// Keypad angka 0-9 + hapus (tanpa keyboard sistem).
class NumberPad extends StatelessWidget {
  const NumberPad({super.key, required this.onDigit, required this.onBackspace});
  final ValueChanged<int> onDigit;
  final VoidCallback onBackspace;

  @override
  Widget build(BuildContext context) {
    Widget key(Key k, Widget child, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.all(4),
          child: Material(
            color: cardColorOf(context),
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              key: k,
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: SizedBox(height: 52, child: Center(child: child)),
            ),
          ),
        );
    Widget digit(int d) => Expanded(
          child: key(
            Key('key-$d'),
            Text('$d',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
            () => onDigit(d),
          ),
        );
    return Column(
      children: [
        for (final row in const [
          [1, 2, 3],
          [4, 5, 6],
          [7, 8, 9],
        ])
          Row(children: [for (final d in row) digit(d)]),
        Row(
          children: [
            const Expanded(child: SizedBox(height: 60)),
            digit(0),
            Expanded(
              child: key(const Key('key-del'),
                  const Icon(Icons.backspace_outlined), onBackspace),
            ),
          ],
        ),
      ],
    );
  }
}
