import 'package:finanza/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Aplikasi terbuka dengan 3 tab navigasi', (tester) async {
    await tester.pumpWidget(const FinanzaApp());
    expect(find.text('Beranda'), findsWidgets);
    expect(find.text('Transaksi'), findsOneWidget);
    expect(find.text('Pengaturan'), findsOneWidget);
  });
}
