import 'dart:io';

import 'package:finanza/main.dart';
import 'package:finanza/screens/settings_screen.dart';
import 'package:finanza/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_service.dart';

Directory tempDir() {
  final d = Directory.systemTemp.createTempSync('finanza_settings');
  addTearDown(() => d.deleteSync(recursive: true));
  return d;
}

bool checked(WidgetTester t, String key) => find
    .descendant(of: find.byKey(Key(key)), matching: find.byIcon(Icons.check))
    .evaluate()
    .isNotEmpty;

void main() {
  // themeMode adalah variabel global: kembalikan ke default antar-tes.
  setUp(() => themeMode.value = ThemeMode.system);
  tearDown(() => themeMode.value = ThemeMode.system);

  group('ThemeStore', () {
    test('file belum ada -> System', () {
      expect(ThemeStore('${tempDir().path}/t.txt').load(), ThemeMode.system);
    });

    test('simpan lalu muat ulang untuk semua mode', () {
      final path = '${tempDir().path}/t.txt';
      for (final m in ThemeMode.values) {
        ThemeStore(path).save(m);
        expect(ThemeStore(path).load(), m); // instance baru = seperti app dibuka lagi
      }
    });

    test('isi file rusak -> System', () {
      final f = File('${tempDir().path}/t.txt')..writeAsStringSync('???');
      expect(ThemeStore(f.path).load(), ThemeMode.system);
    });

    test('folder belum ada dibuat otomatis', () {
      final path = '${tempDir().path}/a/b/t.txt';
      ThemeStore(path).save(ThemeMode.dark);
      expect(ThemeStore(path).load(), ThemeMode.dark);
    });

    test('gagal menulis tidak melempar error', () {
      // path menunjuk ke folder, bukan file -> penulisan gagal
      final store = ThemeStore(tempDir().path);
      expect(() => store.save(ThemeMode.dark), returnsNormally);
    });
  });

  group('SettingsScreen', () {
    testWidgets('menampilkan Tampilan (3 pilihan) dan Tentang', (t) async {
      final notifier = ValueNotifier(ThemeMode.system);
      await t.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SettingsScreen(mode: notifier, onChanged: (_) {}),
        ),
      ));
      expect(find.text('Pengaturan'), findsOneWidget);
      expect(find.text('Tampilan'), findsOneWidget);
      expect(find.text('Light Mode'), findsOneWidget);
      expect(find.text('Dark Mode'), findsOneWidget);
      expect(find.text('System Default'), findsOneWidget);
      expect(find.text('Tentang Finanza'), findsOneWidget);
      // pilihan aktif ditandai
      expect(checked(t, 'theme-system'), isTrue);
      expect(checked(t, 'theme-light'), isFalse);
      expect(checked(t, 'theme-dark'), isFalse);
    });

    testWidgets('memilih tema memanggil onChanged', (t) async {
      final notifier = ValueNotifier(ThemeMode.system);
      final picked = <ThemeMode>[];
      await t.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SettingsScreen(mode: notifier, onChanged: picked.add),
        ),
      ));
      await t.tap(find.byKey(const Key('theme-dark')));
      await t.tap(find.byKey(const Key('theme-light')));
      expect(picked, [ThemeMode.dark, ThemeMode.light]);
    });

    testWidgets('tanda centang mengikuti mode', (t) async {
      final notifier = ValueNotifier(ThemeMode.system);
      await t.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SettingsScreen(mode: notifier, onChanged: (_) {}),
        ),
      ));
      notifier.value = ThemeMode.dark;
      await t.pump();
      expect(checked(t, 'theme-dark'), isTrue);
      expect(checked(t, 'theme-system'), isFalse);
    });

    testWidgets('Tentang membuka halaman berisi nama Finanza', (t) async {
      await t.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SettingsScreen(
              mode: ValueNotifier(ThemeMode.system), onChanged: (_) {}),
        ),
      ));
      await t.tap(find.byKey(const Key('about-tile')));
      await t.pumpAndSettle();
      expect(find.byType(AboutScreen), findsOneWidget);
      expect(find.text('Finanza'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.byType(AboutScreen), findsNothing);
    });
  });

  group('Aplikasi', () {
    Brightness brightness(WidgetTester t) =>
        Theme.of(t.element(find.byType(Scaffold).first)).brightness;

    String logoAsset(WidgetTester t) {
      final img = t.widget<Image>(find.byKey(const Key('header-logo')));
      return (img.image as AssetImage).assetName;
    }

    testWidgets('ganti tema: tampilan, logo header, dan file ikut berubah',
        (t) async {
      final path = '${tempDir().path}/t.txt';
      await t.pumpWidget(FinanzaApp(
          service: FakeService(), themeStore: ThemeStore(path)));
      await t.pumpAndSettle();

      await t.tap(find.text('Pengaturan')); // tab navigasi
      await t.pumpAndSettle();

      await t.tap(find.byKey(const Key('theme-dark')));
      await t.pumpAndSettle();
      expect(brightness(t), Brightness.dark);
      expect(File(path).readAsStringSync(), 'dark');
      expect(checked(t, 'theme-dark'), isTrue);

      await t.tap(find.text('Beranda'));
      await t.pumpAndSettle();
      expect(logoAsset(t), endsWith('finanza_header_logo_dark.png'));

      await t.tap(find.text('Pengaturan'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('theme-light')));
      await t.pumpAndSettle();
      expect(brightness(t), Brightness.light);
      expect(File(path).readAsStringSync(), 'light');

      await t.tap(find.text('Beranda'));
      await t.pumpAndSettle();
      expect(logoAsset(t), endsWith('finanza_header_logo_light.png'));
    });

    testWidgets('tema tersimpan dipakai saat aplikasi dibuka lagi', (t) async {
      final path = '${tempDir().path}/t.txt';
      ThemeStore(path).save(ThemeMode.dark);
      // seperti main(): muat dari file sebelum runApp
      themeMode.value = ThemeStore(path).load();
      await t.pumpWidget(FinanzaApp(
          service: FakeService(), themeStore: ThemeStore(path)));
      await t.pumpAndSettle();
      expect(brightness(t), Brightness.dark);
      expect(logoAsset(t), endsWith('finanza_header_logo_dark.png'));
    });
  });
}
