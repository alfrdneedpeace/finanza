import 'package:flutter/material.dart';

/// Splash polos: hanya warna latar, mengikuti tema aplikasi (Light/Dark).
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  // Harus sama dengan android_res/values*/splash_colors.xml (diperiksa oleh tes).
  static const lightHex = 0xFFE2FCF2; // hijau muda
  static const darkHex = 0xFF002016; // hijau tua

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(backgroundColor: Color(dark ? darkHex : lightHex));
  }
}
