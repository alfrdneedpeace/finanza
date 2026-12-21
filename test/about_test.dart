import 'package:finanza/screens/settings_screen.dart';
import 'package:finanza/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Tentang Finanza menampilkan teks final persis', (t) async {
    await t.pumpWidget(MaterialApp(theme: AppTheme.light, home: const AboutScreen()));

    for (final text in const [
      'Tentang Finanza',
      'Finanza adalah aplikasi pencatat keuangan pribadi yang dirancang untuk membantu pengguna mengelola pemasukan, pengeluaran, dan saldo dengan cara yang sederhana dan terorganisir.',
      'Dikembangkan dengan mengutamakan kesederhanaan, kenyamanan, dan fungsionalitas, Finanza menghadirkan pengalaman pencatatan keuangan yang praktis tanpa fitur yang berlebihan. Dengan antarmuka minimalis dan navigasi yang mudah dipahami, pengguna dapat mencatat transaksi serta memantau kondisi keuangan sehari-hari dengan lebih mudah.',
      'Finanza dirancang sebagai aplikasi yang sepenuhnya offline. Seluruh data transaksi disimpan secara lokal di perangkat pengguna, sehingga tidak memerlukan koneksi internet, registrasi akun, maupun layanan cloud untuk menjalankan fungsi utamanya.',
      'Informasi Aplikasi',
      'Prinsip Pengembangan',
      'Finanza dibangun dengan prinsip bahwa pengelolaan keuangan tidak harus menjadi sesuatu yang rumit. Aplikasi ini berfokus pada fungsi utama yang benar-benar dibutuhkan, dengan tetap memperhatikan kemudahan penggunaan, privasi data, dan pengalaman pengguna.',
      'Kami berharap Finanza dapat menjadi alat sederhana yang membantu pengguna membangun kebiasaan mencatat dan memahami keuangan pribadi dengan lebih baik.',
      'Built with purpose. Made with care.',
      '© 2026 Gracivara Studio. All rights reserved.',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });

  testWidgets('Informasi Aplikasi: label dan nilai', (t) async {
    await t.pumpWidget(MaterialApp(theme: AppTheme.light, home: const AboutScreen()));
    const rows = [
      ('Nama Produk', 'Finanza'),
      ('Versi', '1.0.0'),
      ('Developer', 'Gracivara Studio'),
      ('Founder & Developer', 'Alfrd'),
      ('Platform', 'Android'),
      ('Penyimpanan', 'Lokal (Offline)'),
    ];
    for (final (label, value) in rows) {
      expect(find.text(label), findsOneWidget, reason: label);
      expect(find.text(value), findsOneWidget, reason: value);
    }
  });

  testWidgets('tidak ada halaman Tentang Developer terpisah', (t) async {
    await t.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SettingsScreen(
            mode: ValueNotifier(ThemeMode.system), onChanged: (_) {}),
      ),
    ));
    expect(find.text('Tentang Developer'), findsNothing);
    expect(find.text('Tentang Finanza'), findsOneWidget); // satu-satunya pintu masuk
  });

  testWidgets('bisa di-scroll sampai akhir pada layar kecil', (t) async {
    t.view.physicalSize = const Size(360, 640);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: AppTheme.light, home: const AboutScreen()));
    await t.scrollUntilVisible(
        find.text('© 2026 Gracivara Studio. All rights reserved.'), 300,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Built with purpose. Made with care.'), findsOneWidget);
  });
}
