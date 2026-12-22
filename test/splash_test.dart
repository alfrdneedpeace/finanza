import 'dart:async';
import 'dart:io';

import 'package:finanza/main.dart';
import 'package:finanza/screens/splash_screen.dart';
import 'package:finanza/services/transaction_service.dart';
import 'package:finanza/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_service.dart';

Widget app(ThemeMode mode) => MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
      home: const SplashScreen(),
    );

Color? background(WidgetTester t) =>
    t.widget<Scaffold>(find.byType(Scaffold)).backgroundColor;

String hex(int argb) =>
    '#${(argb & 0xFFFFFF).toRadixString(16).toUpperCase().padLeft(6, '0')}';

void main() {
  setUp(() => themeMode.value = ThemeMode.system);
  tearDown(() => themeMode.value = ThemeMode.system);

  group('SplashScreen', () {
    testWidgets('Light Mode: hijau muda polos', (t) async {
      await t.pumpWidget(app(ThemeMode.light));
      expect(background(t), const Color(SplashScreen.lightHex));
    });

    testWidgets('Dark Mode: hijau tua polos', (t) async {
      await t.pumpWidget(app(ThemeMode.dark));
      expect(background(t), const Color(SplashScreen.darkHex));
    });

    testWidgets('pilihan tema pengguna mengalahkan tema sistem', (t) async {
      t.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      await t.pumpWidget(app(ThemeMode.dark));
      expect(background(t), const Color(SplashScreen.darkHex));
    });

    testWidgets('System Default mengikuti sistem', (t) async {
      t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      await t.pumpWidget(app(ThemeMode.system));
      expect(background(t), const Color(SplashScreen.darkHex));
    });

    testWidgets('polos: tanpa gambar, logo, teks, ikon, atau animasi', (t) async {
      await t.pumpWidget(app(ThemeMode.light));
      await t.pumpAndSettle();
      final splash = find.byType(SplashScreen);
      for (final type in [Image, Text, Icon, AnimatedOpacity, FadeTransition]) {
        expect(find.descendant(of: splash, matching: find.byType(type)),
            findsNothing,
            reason: '$type');
      }
    });
  });

  group('FinanzaBoot', () {
    testWidgets('splash saat database dibuka, Beranda segera setelah siap',
        (t) async {
      final c = Completer<TransactionService>();
      await t.pumpWidget(
          FinanzaBoot(store: ThemeStore('/tmp/tidak-dipakai'), open: () => c.future));
      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.byType(MainShell), findsNothing);

      c.complete(FakeService());
      await t.pump();
      await t.pump(); // tanpa menunggu durasi apa pun
      expect(find.byType(SplashScreen), findsNothing);
      expect(find.byType(MainShell), findsOneWidget);
    });

    testWidgets('splash memakai tema pilihan pengguna', (t) async {
      themeMode.value = ThemeMode.dark;
      t.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      final c = Completer<TransactionService>();
      await t.pumpWidget(
          FinanzaBoot(store: ThemeStore('/tmp/tidak-dipakai'), open: () => c.future));
      expect(background(t), const Color(SplashScreen.darkHex));
    });

    testWidgets('database gagal dibuka: pesan, bukan splash selamanya', (t) async {
      await t.pumpWidget(FinanzaBoot(
        store: ThemeStore('/tmp/tidak-dipakai'),
        open: () => Future<TransactionService>.error(StateError('rusak')),
      ));
      await t.pumpAndSettle();
      expect(find.text('Gagal membuka database.'), findsOneWidget);
      expect(find.byType(SplashScreen), findsNothing);
    });
  });

  group('Konfigurasi Android native splash', () {
    String read(String p) => File(p).readAsStringSync();

    test('warna native = warna Dart (terang dan gelap)', () {
      expect(read('android_res/values/splash_colors.xml'),
          contains('name="splash_background">${hex(SplashScreen.lightHex)}<'));
      expect(read('android_res/values-night/splash_colors.xml'),
          contains('name="splash_background">${hex(SplashScreen.darkHex)}<'));
    });

    test('LaunchTheme terang dan gelap memakai warna splash', () {
      for (final f in [
        'android_res/values/styles.xml',
        'android_res/values-night/styles.xml',
      ]) {
        final s = read(f);
        expect(s, contains('name="LaunchTheme"'), reason: f);
        expect(s, contains('android:windowBackground">@color/splash_background'),
            reason: f);
        expect(s, contains('name="NormalTheme"'), reason: f);
      }
    });

    test('Android 12+: splash sistem hanya warna, ikon dikosongkan', () {
      for (final f in [
        'android_res/values-v31/styles.xml',
        'android_res/values-night-v31/styles.xml',
      ]) {
        final s = read(f);
        expect(s, contains('windowSplashScreenBackground">@color/splash_background'),
            reason: f);
        expect(s, contains('windowSplashScreenAnimatedIcon">@drawable/splash_empty'),
            reason: f);
      }
      expect(File('android_res/drawable/splash_empty.xml').existsSync(), isTrue);
    });
  });
}
