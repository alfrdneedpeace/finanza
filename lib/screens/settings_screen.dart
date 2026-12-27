import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import '../services/auto_backup.dart';
import '../services/backup_service.dart';
import '../services/format.dart';
import '../services/restore_service.dart';
import '../services/file_saver.dart';
import '../services/transaction_service.dart';
import '../theme/app_theme.dart';
import '../widgets/soft_card.dart';

/// Pengaturan: Tampilan (tema) dan Tentang.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.mode,
    required this.onChanged,
    this.service,
    this.saveBackup = saveWithPicker,
    this.autoBackup,
    this.pickRestoreFile = pickBackupBytes,
  });
  final ValueListenable<ThemeMode> mode;
  final ValueChanged<ThemeMode> onChanged;

  /// Bagian Data (Backup) hanya tampil jika service diberikan.
  final TransactionService? service;
  final BackupSaver saveBackup;
  final AutoBackup? autoBackup;
  final RestorePicker pickRestoreFile;

  static const _options = [
    (ThemeMode.light, 'Light Mode', Icons.light_mode_outlined),
    (ThemeMode.dark, 'Dark Mode', Icons.dark_mode_outlined),
    (ThemeMode.system, 'System Default', Icons.brightness_auto_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Pengaturan',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
          _title('Tampilan'),
          SoftCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: ValueListenableBuilder<ThemeMode>(
              valueListenable: mode,
              builder: (_, current, __) => Column(
                children: [
                  for (final (m, label, icon) in _options)
                    _inkTile(
                      ListTile(
                        key: Key('theme-${m.name}'),
                        leading: Icon(icon),
                        title: Text(label),
                        trailing: current == m
                            ? const Icon(Icons.check, color: AppTheme.emerald)
                            : null,
                        onTap: () => onChanged(m),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (service != null) ...[
            _title('Data'),
            SoftCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  if (autoBackup != null)
                    ListenableBuilder(
                      listenable: autoBackup!,
                      builder: (ctx, _) => _inkTile(
                        ListTile(
                          key: const Key('auto-backup-tile'),
                          leading: const Icon(Icons.autorenew),
                          title: const Text('Backup Otomatis'),
                          subtitle: Text(_autoStatus(autoBackup!)),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _chooseFolder(ctx),
                        ),
                      ),
                    ),
                  _inkTile(
                    ListTile(
                      key: const Key('backup-tile'),
                      leading: const Icon(Icons.upload_file_outlined),
                      title: const Text('Backup Data'),
                      subtitle: const Text('Simpan semua transaksi ke file JSON'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _backup(context),
                    ),
                  ),
                  _inkTile(
                    ListTile(
                      key: const Key('restore-tile'),
                      leading: const Icon(Icons.restore),
                      title: const Text('Restore Manual'),
                      subtitle: const Text('Pulihkan transaksi dari file backup JSON'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _restore(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
          _title('Tentang'),
          SoftCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: _inkTile(
              ListTile(
                key: const Key('about-tile'),
                leading: const Icon(Icons.info_outline),
                title: const Text('Tentang Finanza'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _hm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  static String _autoStatus(AutoBackup b) {
    if (!b.configured) return 'Belum aktif. Ketuk untuk memilih folder Finanza.';
    if (b.lastError != null) return 'Gagal: ${b.lastError}';
    if (b.notice != null) return b.notice!;
    final t = b.lastSuccess;
    return t == null
        ? 'Aktif. Menunggu perubahan data.'
        : 'Aktif. Terakhir disimpan ${tanggalPendek(t)}, ${_hm(t)}.';
  }

  /// Pilih folder backup otomatis (izin diminta sekali; disimpan permanen).
  Future<void> _chooseFolder(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Backup Otomatis'),
        content: const Text(autoBackupExplanation),
        actions: [
          TextButton(
            key: const Key('auto-cancel'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            key: const Key('auto-choose'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Pilih Folder'),
          ),
        ],
      ),
    );
    if (go != true) return;
    final r = await autoBackup!.chooseFolder();
    messenger.showSnackBar(SnackBar(content: Text(chooseFolderMessage(r))));
  }

  /// Restore manual: validasi penuh -> ringkasan + konfirmasi -> ganti data
  /// secara atomik. File tidak valid / batal / gagal tidak mengubah database.
  Future<void> _restore(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    void say(String m) => messenger.showSnackBar(SnackBar(content: Text(m)));
    final BackupData data;
    try {
      final bytes = await pickRestoreFile();
      if (bytes == null) return; // dibatalkan
      data = parseBackup(utf8.decode(bytes));
    } on BackupFormatException catch (e) {
      say('File backup tidak valid: ${e.message}');
      return;
    } on FormatException {
      say('File backup tidak valid: isi file bukan teks yang benar.');
      return;
    } catch (_) {
      say('File tidak dapat dibaca. Coba lagi.');
      return;
    }
    if (!context.mounted) return;
    final n = data.transactions.length;
    final t = data.exportedAt;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore Data?'),
        content: Text('Backup tanggal ${tanggalPendek(t)}, ${_hm(t)}\n'
            'Jumlah transaksi: $n\n\n'
            'Restore akan MENGGANTI seluruh data transaksi saat ini. '
            'Tindakan ini tidak dapat dibatalkan.'),
        actions: [
          TextButton(
            key: const Key('cancel-restore'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            key: const Key('confirm-restore'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Restore',
                style: TextStyle(color: AppTheme.expense)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await service!.replaceAll(data.transactions);
      say('Restore berhasil: $n transaksi dipulihkan.');
    } catch (_) {
      say('Restore gagal. Data lama tidak berubah.');
    }
  }

  /// Backup hanya MEMBACA database. Dibatalkan = tanpa notifikasi.
  Future<void> _backup(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    void say(String m) => messenger.showSnackBar(SnackBar(content: Text(m)));
    final now = DateTime.now();
    try {
      final txs = await service!.all();
      final bytes = Uint8List.fromList(utf8.encode(buildBackupJson(txs, now)));
      final saved = await saveBackup(backupFileName(now), bytes);
      if (saved != null) say('Backup berhasil disimpan.');
    } catch (_) {
      say('Backup gagal. Coba lagi.');
    }
  }

  /// ListTile di dalam kartu berlatar warna: beri Material transparan sendiri
  /// agar ripple terlihat (di atas latar kartu) dan tidak memicu error Flutter.
  static Widget _inkTile(Widget tile) => Material(
        type: MaterialType.transparency,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(20),
        child: tile,
      );

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 10),
        child: Text(t,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      );
}

/// Halaman Tentang Finanza (satu halaman; tidak ada halaman Developer terpisah).
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const _info = [
    ('Nama Produk', 'Finanza'),
    ('Versi', '1.0.0'),
    ('Developer', 'Gracivara Studio'),
    ('Founder & Developer', 'Alfrd'),
    ('Platform', 'Android'),
    ('Penyimpanan', 'Lokal (Offline)'),
  ];

  @override
  Widget build(BuildContext context) {
    final muted = mutedOf(context);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text('Tentang Finanza',
            style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _p('Finanza adalah aplikasi pencatat keuangan pribadi yang dirancang untuk membantu pengguna mengelola pemasukan, pengeluaran, dan saldo dengan cara yang sederhana dan terorganisir.'),
            _p('Dikembangkan dengan mengutamakan kesederhanaan, kenyamanan, dan fungsionalitas, Finanza menghadirkan pengalaman pencatatan keuangan yang praktis tanpa fitur yang berlebihan. Dengan antarmuka minimalis dan navigasi yang mudah dipahami, pengguna dapat mencatat transaksi serta memantau kondisi keuangan sehari-hari dengan lebih mudah.'),
            _p('Finanza dirancang sebagai aplikasi yang sepenuhnya offline. Seluruh data transaksi disimpan secara lokal di perangkat pengguna, sehingga tidak memerlukan koneksi internet, registrasi akun, maupun layanan cloud untuk menjalankan fungsi utamanya.'),
            _h('Informasi Aplikasi'),
            SoftCard(
              child: Column(
                children: [
                  for (final (label, value) in _info)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(label, style: TextStyle(color: muted)),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(value,
                                textAlign: TextAlign.right,
                                style:
                                    const TextStyle(fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            _h('Prinsip Pengembangan'),
            _p('Finanza dibangun dengan prinsip bahwa pengelolaan keuangan tidak harus menjadi sesuatu yang rumit. Aplikasi ini berfokus pada fungsi utama yang benar-benar dibutuhkan, dengan tetap memperhatikan kemudahan penggunaan, privasi data, dan pengalaman pengguna.'),
            _p('Kami berharap Finanza dapat menjadi alat sederhana yang membantu pengguna membangun kebiasaan mencatat dan memahami keuangan pribadi dengan lebih baik.'),
            const SizedBox(height: 16),
            const Center(
              child: Text('Built with purpose. Made with care.',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text('© 2026 Gracivara Studio. All rights reserved.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: muted)),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _h(String t) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 10),
        child: Text(t,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      );

  static Widget _p(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Text(t, style: const TextStyle(height: 1.5)),
      );
}
