import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart' show getDatabasesPath;
import 'database/app_database.dart';
import 'screens/home_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/transactions_screen.dart';
import 'services/transaction_service.dart';
import 'theme/app_theme.dart';

/// Mode tampilan. Default mengikuti sistem Android.
final ValueNotifier<ThemeMode> themeMode = ValueNotifier(ThemeMode.system);

/// Menyimpan pilihan tema di file kecil lokal (tanpa dependency).
/// Isi file tidak valid / tidak ada / gagal dibaca -> System.
class ThemeStore {
  ThemeStore(this.path);
  final String path;

  ThemeMode load() {
    try {
      final v = File(path).readAsStringSync().trim();
      return ThemeMode.values
          .firstWhere((m) => m.name == v, orElse: () => ThemeMode.system);
    } catch (_) {
      return ThemeMode.system;
    }
  }

  void save(ThemeMode mode) {
    try {
      final f = File(path);
      f.parent.createSync(recursive: true);
      f.writeAsStringSync(mode.name, flush: true);
    } catch (_) {
      // Gagal menyimpan tidak boleh membuat aplikasi error; tema tetap berlaku.
    }
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = ThemeStore('${await getDatabasesPath()}/finanza_theme.txt');
  themeMode.value = store.load();
  // Mulai memuat artwork splash sebelum frame pertama (sesuai tema tersimpan).
  SplashScreen.warmUp(themeMode.value,
      WidgetsBinding.instance.platformDispatcher.platformBrightness);
  // Splash langsung tampil; database dibuka di latar, lalu langsung ke Beranda.
  runApp(FinanzaBoot(store: store));
}

Future<TransactionService> _openService() async =>
    TransactionService(await AppDatabase.open());

/// Menampilkan artwork splash MINIMAL [minSplash] (dan sampai database siap),
/// lalu langsung ke Beranda. Tanpa durasi minimum, database yang cepat terbuka
/// membuat artwork diganti Beranda sebelum sempat terlihat.
class FinanzaBoot extends StatefulWidget {
  const FinanzaBoot({
    super.key,
    required this.store,
    this.open = _openService,
    this.minSplash = SplashScreen.minDuration,
  });
  final ThemeStore store;
  final Future<TransactionService> Function() open;
  final Duration minSplash;

  @override
  State<FinanzaBoot> createState() => _FinanzaBootState();
}

class _FinanzaBootState extends State<FinanzaBoot> {
  Timer? _minTimer;
  late final Future<TransactionService> _service = _boot();

  Future<TransactionService> _boot() async {
    final minimum = Completer<void>();
    _minTimer = Timer(widget.minSplash, minimum.complete);
    final TransactionService service;
    try {
      service = await widget.open(); // berjalan paralel dengan hitung mundur
    } catch (_) {
      _minTimer?.cancel(); // gagal: tampilkan pesan error segera
      rethrow;
    }
    await minimum.future;
    return service;
  }

  @override
  void dispose() {
    _minTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<TransactionService>(
      future: _service,
      builder: (context, snap) {
        final service = snap.data;
        if (service != null) {
          return FinanzaApp(service: service, themeStore: widget.store);
        }
        return _themed(
            snap.hasError ? const _StartupError() : const SplashScreen());
      },
    );
  }
}

class _StartupError extends StatelessWidget {
  const _StartupError();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: Text('Gagal membuka database.')));
}

/// MaterialApp sementara (splash/error) dengan tema pilihan pengguna.
Widget _themed(Widget home) => ValueListenableBuilder<ThemeMode>(
      valueListenable: themeMode,
      builder: (_, mode, __) => MaterialApp(
        title: 'Finanza',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        home: home,
      ),
    );

class FinanzaApp extends StatelessWidget {
  const FinanzaApp({super.key, required this.service, this.themeStore});
  final TransactionService service;
  final ThemeStore? themeStore;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeMode,
      builder: (_, mode, __) => MaterialApp(
        title: 'Finanza',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        home: MainShell(service: service, themeStore: themeStore),
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.service, this.themeStore});
  final TransactionService service;
  final ThemeStore? themeStore;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  void _setTheme(ThemeMode m) {
    themeMode.value = m;
    widget.themeStore?.save(m);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(
          service: widget.service, onSeeAll: () => setState(() => _index = 1)),
      TransactionsScreen(service: widget.service),
      SettingsScreen(
          mode: themeMode, onChanged: _setTheme, service: widget.service),
    ];
    return Scaffold(
      body: SafeArea(child: IndexedStack(index: _index, children: pages)),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Beranda'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), label: 'Transaksi'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Pengaturan'),
        ],
      ),
    );
  }
}
