import 'dart:io';

import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart' show getDatabasesPath;
import 'database/app_database.dart';
import 'screens/home_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/transactions_screen.dart';
import 'services/auto_backup.dart';
import 'services/backup_folder.dart';
import 'services/file_saver.dart';
import 'services/restore_service.dart';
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
  final dir = await getDatabasesPath();
  final store = ThemeStore('$dir/finanza_theme.txt');
  themeMode.value = store.load();
  // Splash langsung tampil; database dibuka di latar, lalu langsung ke Beranda.
  runApp(FinanzaBoot(
    store: store,
    backupConfig: BackupConfigStore('$dir/finanza_backup_config.json'),
    backupFolder: SafBackupFolder(),
  ));
}

Future<TransactionService> _openService() async =>
    TransactionService(await AppDatabase.open());

/// Splash polos selama database dibuka (tanpa durasi buatan), lalu Beranda.
class FinanzaBoot extends StatefulWidget {
  const FinanzaBoot({
    super.key,
    required this.store,
    this.open = _openService,
    this.backupConfig,
    this.backupFolder,
  });
  final ThemeStore store;
  final Future<TransactionService> Function() open;

  /// Backup otomatis aktif hanya jika keduanya diberikan.
  final BackupConfigStore? backupConfig;
  final BackupFolder? backupFolder;

  @override
  State<FinanzaBoot> createState() => _FinanzaBootState();
}

class _Ready {
  const _Ready(this.service, this.autoBackup);
  final TransactionService service;
  final AutoBackup? autoBackup;
}

class _FinanzaBootState extends State<FinanzaBoot> {
  late final Future<_Ready> _ready = _boot();
  AutoBackup? _autoBackup;

  /// Backup otomatis dibuat HANYA setelah database selesai dibuka.
  Future<_Ready> _boot() async {
    final service = await widget.open();
    final cfg = widget.backupConfig;
    final folder = widget.backupFolder;
    if (cfg != null && folder != null) {
      _autoBackup = AutoBackup(service: service, config: cfg, folder: folder);
    }
    return _Ready(service, _autoBackup);
  }

  @override
  void dispose() {
    _autoBackup?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_Ready>(
      future: _ready,
      builder: (context, snap) {
        final ready = snap.data;
        if (ready != null) {
          return FinanzaApp(
              service: ready.service,
              themeStore: widget.store,
              autoBackup: ready.autoBackup);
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
  const FinanzaApp({
    super.key,
    required this.service,
    this.themeStore,
    this.autoBackup,
    this.pickRestore,
  });
  final TransactionService service;
  final ThemeStore? themeStore;
  final AutoBackup? autoBackup;
  final RestorePicker? pickRestore;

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
        home: MainShell(
          service: service,
          themeStore: themeStore,
          autoBackup: autoBackup,
          pickRestore: pickRestore,
        ),
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    required this.service,
    this.themeStore,
    this.autoBackup,
    this.pickRestore,
  });
  final TransactionService service;
  final ThemeStore? themeStore;
  final AutoBackup? autoBackup;
  final RestorePicker? pickRestore;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  String? _shownBackupError;

  @override
  void initState() {
    super.initState();
    final b = widget.autoBackup;
    if (b != null) {
      b.addListener(_onBackupChanged);
      if (b.needsSetupPrompt) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _askSetup());
      }
    }
  }

  @override
  void dispose() {
    widget.autoBackup?.removeListener(_onBackupChanged);
    super.dispose();
  }

  void _say(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  /// Kegagalan backup otomatis ditampilkan jelas (transaksi tetap tersimpan).
  void _onBackupChanged() {
    final e = widget.autoBackup?.lastError;
    if (e == null) {
      _shownBackupError = null;
    } else if (e != _shownBackupError) {
      _shownBackupError = e;
      if (mounted) _say(e);
    }
  }

  /// Penggunaan pertama: tawarkan pemilihan folder (izin hanya diminta sekali).
  Future<void> _askSetup() async {
    final b = widget.autoBackup;
    if (b == null || !mounted || !b.needsSetupPrompt) return;
    b.markPrompted();
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Aktifkan Backup Otomatis?'),
        content: const Text(autoBackupExplanation),
        actions: [
          TextButton(
            key: const Key('setup-later'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Nanti'),
          ),
          TextButton(
            key: const Key('setup-choose'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Pilih Folder'),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;
    final r = await b.chooseFolder();
    if (mounted) _say(chooseFolderMessage(r));
  }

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
        mode: themeMode,
        onChanged: _setTheme,
        service: widget.service,
        autoBackup: widget.autoBackup,
        pickRestoreFile: widget.pickRestore ?? pickBackupBytes,
      ),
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
