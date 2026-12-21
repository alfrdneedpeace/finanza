import 'package:flutter/material.dart';

/// Splash: artwork portrait penuh (logo + tulisan sudah ada di gambar).
/// Light/Dark mengikuti tema aplikasi (pilihan pengguna), bukan hanya sistem.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  // Harus sama dengan android_res/values*/splash_colors.xml (diperiksa oleh tes).
  static const lightHex = 0xFFE2FCF2;
  static const darkHex = 0xFF002016;
  static const lightAsset = 'assets/images/finanza_splash_light_v3.png';
  static const darkAsset = 'assets/images/finanza_splash_dark.png';

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    return Scaffold(
      backgroundColor: Color(dark ? darkHex : lightHex),
      body: SizedBox.expand(
        child: Image.asset(
          dark ? darkAsset : lightAsset,
          key: const Key('splash-image'),
          // Potret: penuhi layar tanpa mengubah rasio (logo di tengah tetap utuh).
          // Lanskap: tampilkan utuh agar logo tidak terpotong.
          fit: landscape ? BoxFit.contain : BoxFit.cover,
          alignment: Alignment.center,
          gaplessPlayback: true,
        ),
      ),
    );
  }
}
