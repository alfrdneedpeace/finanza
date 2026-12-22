import 'package:flutter/material.dart';

/// Splash: artwork penuh (logo + tulisan sudah ada di gambar), TANPA dipotong.
/// Light/Dark mengikuti tema aplikasi (pilihan pengguna), bukan hanya sistem.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  // Harus sama dengan android_res/values*/splash_colors.xml (diperiksa oleh tes).
  static const lightHex = 0xFFE2FCF2;
  static const darkHex = 0xFF002016;
  static const lightAsset = 'assets/images/finanza_splash_light_v3.png';
  static const darkAsset = 'assets/images/finanza_splash_dark.png';

  /// Lama splash minimal ditampilkan sebelum Beranda.
  static const minDuration = Duration(milliseconds: 1500);

  static String assetFor(ThemeMode mode, Brightness system) {
    final dark = mode == ThemeMode.dark ||
        (mode == ThemeMode.system && system == Brightness.dark);
    return dark ? darkAsset : lightAsset;
  }

  /// Mulai memuat artwork sebelum frame pertama agar langsung tampil.
  static void warmUp(ThemeMode mode, Brightness system) {
    AssetImage(assetFor(mode, system)).resolve(ImageConfiguration.empty);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: Color(dark ? darkHex : lightHex),
      body: SizedBox.expand(
        child: Image.asset(
          dark ? darkAsset : lightAsset,
          key: const Key('splash-image'),
          // contain: seluruh artwork terlihat, rasio tetap, tidak ada yang terpotong.
          fit: BoxFit.contain,
          alignment: Alignment.center,
          gaplessPlayback: true,
        ),
      ),
    );
  }
}
