import 'package:finanza/main.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_service.dart';

void main() {
  testWidgets('Aplikasi terbuka dengan 3 tab navigasi', (tester) async {
    await tester.pumpWidget(FinanzaApp(service: FakeService()));
    await tester.pumpAndSettle();
    expect(find.text('Beranda'), findsWidgets);
    expect(find.text('Transaksi'), findsOneWidget);
    expect(find.text('Pengaturan'), findsOneWidget);
  });
}
