import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:finanza/main.dart';
import 'package:finanza/screens/splash_screen.dart';
import 'package:finanza/services/transaction_service.dart';
import 'package:finanza/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

import 'fake_service.dart';

Widget app(ThemeMode mode) => MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
      home: const SplashScreen(),
    );

String assetOf(WidgetTester t) =>
    ((t.widget<Image>(find.byKey(const Key('splash-image'))).image) as AssetImage)
        .assetName;

String hex(int argb) =>
    '#${(argb & 0xFFFFFF).toRadixString(16).toUpperCase().padLeft(6, '0')}';

void main() {
  setUp(() => themeMode.value = ThemeMode.system);
  tearDown(() => themeMode.value = ThemeMode.system);

  group('SplashScreen', () {
    testWidgets('Light Mode: pakai finanza_splash_light_v3.png', (t) async {
      await t.pumpWidget(app(ThemeMode.light));
      expect(assetOf(t), 'assets/images/finanza_splash_light_v3.png');
      expect(t.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
          const Color(SplashScreen.lightHex));
    });

    testWidgets('Dark Mode: pakai finanza_splash_dark.png', (t) async {
      await t.pumpWidget(app(ThemeMode.dark));
      expect(assetOf(t), 'assets/images/finanza_splash_dark.png');
      expect(t.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
          const Color(SplashScreen.darkHex));
    });

    testWidgets('pilihan tema pengguna mengalahkan tema sistem', (t) async {
      t.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      await t.pumpWidget(app(ThemeMode.dark));
      expect(assetOf(t), 'assets/images/finanza_splash_dark.png');
    });

    testWidgets('System Default mengikuti sistem', (t) async {
      t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      await t.pumpWidget(app(ThemeMode.system));
      expect(assetOf(t), 'assets/images/finanza_splash_dark.png');
    });

    testWidgets('hanya artwork: tanpa logo/teks kedua dan tanpa animasi',
        (t) async {
      await t.pumpWidget(app(ThemeMode.light));
      // Tidak ada animasi yang berjalan terus (pumpAndSettle akan timeout bila ada).
      await t.pumpAndSettle();

      // Periksa hanya isi SplashScreen. FadeTransition lain di pohon widget milik
      // transisi route bawaan MaterialApp (berada DI LUAR SplashScreen).
      final splash = find.byType(SplashScreen);
      expect(find.descendant(of: splash, matching: find.byType(Image)),
          findsOneWidget);
      expect(find.descendant(of: splash, matching: find.byType(Text)),
          findsNothing);
      expect(find.descendant(of: splash, matching: find.byType(AnimatedOpacity)),
          findsNothing);
      expect(find.descendant(of: splash, matching: find.byType(FadeTransition)),
          findsNothing);
      // Gambar tampil langsung, tanpa efek fade-in.
      expect(t.widget<Image>(find.byKey(const Key('splash-image'))).frameBuilder,
          isNull);
    });

    testWidgets('potret: seluruh artwork terlihat tanpa dipotong (contain)',
        (t) async {
      t.view.physicalSize = const Size(900, 2000);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(app(ThemeMode.light));
      final img = t.widget<Image>(find.byKey(const Key('splash-image')));
      expect(img.fit, BoxFit.contain);
      expect(img.alignment, Alignment.center);
    });

    testWidgets('lanskap: tetap contain', (t) async {
      t.view.physicalSize = const Size(2000, 900);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(app(ThemeMode.dark));
      expect(t.widget<Image>(find.byKey(const Key('splash-image'))).fit,
          BoxFit.contain);
    });

    test('assetFor: tema pilihan pengguna dan sistem', () {
      expect(SplashScreen.assetFor(ThemeMode.dark, Brightness.light),
          SplashScreen.darkAsset);
      expect(SplashScreen.assetFor(ThemeMode.light, Brightness.dark),
          SplashScreen.lightAsset);
      expect(SplashScreen.assetFor(ThemeMode.system, Brightness.dark),
          SplashScreen.darkAsset);
      expect(SplashScreen.assetFor(ThemeMode.system, Brightness.light),
          SplashScreen.lightAsset);
    });
  });

  group('FinanzaBoot', () {
    testWidgets('artwork tampil minimal 1,5 detik, lalu langsung Beranda',
        (t) async {
      await t.pumpWidget(FinanzaBoot(
          store: ThemeStore('/tmp/tidak-dipakai'),
          open: () async => FakeService())); // database siap seketika
      await t.pump(const Duration(milliseconds: 1400));
      expect(find.byType(SplashScreen), findsOneWidget); // masih splash
      expect(find.byType(MainShell), findsNothing);

      await t.pump(const Duration(milliseconds: 200));
      await t.pump();
      expect(find.byType(SplashScreen), findsNothing);
      expect(find.byType(MainShell), findsOneWidget);
    });

    testWidgets('splash saat database dibuka, lalu langsung Beranda', (t) async {
      final c = Completer<TransactionService>();
      await t.pumpWidget(
          FinanzaBoot(store: ThemeStore('/tmp/tidak-dipakai'), open: () => c.future));
      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.byType(MainShell), findsNothing);

      c.complete(FakeService());
      await t.pump(); // database siap, tapi durasi minimum belum habis
      expect(find.byType(SplashScreen), findsOneWidget);

      await t.pump(SplashScreen.minDuration); // durasi minimum habis
      await t.pump();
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
      expect(assetOf(t), 'assets/images/finanza_splash_dark.png');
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

  group('Aset artwork', () {
    // Memastikan aset benar-benar terdaftar di bundle dan berupa PNG valid
    // (bukan sekadar widget yang membuat Image tanpa memuatnya).
    Future<ui.Image> decode(WidgetTester t, String path) async {
      final data = await t.runAsync(() => rootBundle.load(path));
      final codec = await t.runAsync(
          () => ui.instantiateImageCodec(data!.buffer.asUint8List()));
      final frame = await t.runAsync(() => codec!.getNextFrame());
      return frame!.image;
    }

    testWidgets('Dark: terdaftar dan terbaca (841x1870)', (t) async {
      final img = await decode(t, SplashScreen.darkAsset);
      expect((img.width, img.height), (841, 1870));
    });

    testWidgets('Light v3: terdaftar dan terbaca (941x1672)', (t) async {
      final img = await decode(t, SplashScreen.lightAsset);
      expect((img.width, img.height), (941, 1672));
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

    test('artwork terdaftar sebagai aset', () {
      expect(File('assets/images/finanza_splash_dark.png').existsSync(), isTrue);
      expect(File('assets/images/finanza_splash_light_v3.png').existsSync(), isTrue);
      expect(read('pubspec.yaml'), contains('assets/images/'));
    });
  });
}
