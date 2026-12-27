import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import 'backup_folder.dart';
import 'backup_service.dart';
import 'transaction_service.dart';

/// Pengaturan backup otomatis di file kecil lokal (tanpa dependency).
class BackupConfigStore {
  BackupConfigStore(this.path) {
    _load();
  }
  final String path;

  /// URI folder "Finanza" yang sudah diberi izin (null = belum dipilih).
  String? folderUri;

  /// Sudah pernah ditawari memilih folder (agar tidak menanyakan terus).
  bool prompted = false;

  void _load() {
    try {
      final d = jsonDecode(File(path).readAsStringSync());
      if (d is Map<String, dynamic>) {
        final u = d['folder_uri'];
        folderUri = u is String && u.isNotEmpty ? u : null;
        prompted = d['prompted'] == true;
      }
    } catch (_) {
      // file belum ada / rusak -> pengaturan awal
    }
  }

  void save() {
    try {
      final f = File(path);
      f.parent.createSync(recursive: true);
      f.writeAsStringSync(
          jsonEncode({'folder_uri': folderUri, 'prompted': prompted}),
          flush: true);
    } catch (_) {}
  }
}

enum ChooseFolderResult { cancelled, enabled, failed }

/// Backup otomatis: setiap perubahan transaksi (tambah/edit/hapus yang
/// berhasil) menulis ulang SATU file `finanza_auto_backup.json`.
///
/// - Dibuat hanya setelah database siap (lihat FinanzaBoot).
/// - Perubahan berdekatan digabung: selalu menulis keadaan TERBARU.
/// - Tulis ke file sementara dulu, lalu ganti file utama; backup lama tidak
///   dihapus sebelum yang baru tersimpan.
/// - Gagal backup TIDAK membatalkan transaksi (hanya mengubah status).
/// - Database kosong tidak pernah menulis/menimpa backup.
class AutoBackup extends ChangeNotifier {
  AutoBackup({
    required this.service,
    required this.config,
    required this.folder,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    service.addListener(_onChange);
  }

  static const fileName = 'finanza_auto_backup.json';
  static const tempName = 'finanza_auto_backup.json.tmp';

  final TransactionService service;
  final BackupConfigStore config;
  final BackupFolder folder;
  final DateTime Function() _clock;

  bool _running = false;
  bool _dirty = false;
  bool _disposed = false;
  final List<Completer<void>> _idle = [];

  DateTime? lastSuccess;

  /// Pesan kegagalan terakhir (null = terakhir berhasil / belum ada).
  String? lastError;

  /// Pemberitahuan non-error (mis. backup lama dipertahankan).
  String? notice;

  /// Penulisan async bisa selesai setelah dispose: jangan notifikasi lagi.
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  bool get configured => config.folderUri != null;
  bool get running => _running;
  bool get needsSetupPrompt => !configured && !config.prompted;

  void markPrompted() {
    config.prompted = true;
    config.save();
  }

  /// Pemilihan folder satu kali. Backup awal dibuat bila ada data.
  /// Aman terhadap dispose: setelah dispose tidak ada perubahan/notifikasi.
  Future<ChooseFolderResult> chooseFolder() async {
    if (_disposed) return ChooseFolderResult.cancelled;
    try {
      final uri = await folder.pickFolder();
      if (_disposed) return ChooseFolderResult.cancelled;
      if (uri == null) return ChooseFolderResult.cancelled;
      config.folderUri = uri;
      config.prompted = true;
      config.save();
      lastError = null;
      notice = null;
      _notify();
      _schedule();
      return ChooseFolderResult.enabled;
    } catch (_) {
      if (_disposed) return ChooseFolderResult.cancelled;
      lastError = 'Folder tidak dapat dipilih. Coba lagi.';
      _notify();
      return ChooseFolderResult.failed;
    }
  }

  void _onChange() {
    if (configured) _schedule();
  }

  void _schedule() {
    if (_disposed) return;
    _dirty = true;
    if (!_running) _run();
  }

  /// Selesai saat tidak ada penulisan yang berjalan/menunggu (untuk tes).
  /// Tidak pernah menggantung: dibebaskan juga saat dispose.
  Future<void> whenIdle() {
    if (_disposed || (!_running && !_dirty)) return Future<void>.value();
    final c = Completer<void>();
    _idle.add(c);
    return c.future;
  }

  Future<void> _run() async {
    _running = true;
    try {
      while (_dirty && !_disposed) {
        _dirty = false;
        await _writeOnce();
      }
    } finally {
      _running = false;
      for (final c in _idle) {
        if (!c.isCompleted) c.complete();
      }
      _idle.clear();
    }
  }

  /// Setiap `await` diikuti pemeriksaan `_disposed`: setelah dispose tidak ada
  /// langkah tulis berikutnya, perubahan status, atau notifikasi.
  Future<void> _writeOnce() async {
    final uri = config.folderUri;
    if (uri == null || _disposed) return;
    try {
      final txs = await service.all();
      if (_disposed) return;
      if (txs.isEmpty) {
        // Tidak ada yang perlu dicadangkan; data kosong tidak pernah menulis
        // atau menimpa backup.
        final exists = await folder.exists(uri, fileName);
        if (_disposed) return;
        lastError = null;
        notice = exists ? 'Data kosong: backup lama dipertahankan.' : null;
      } else {
        final bytes =
            Uint8List.fromList(utf8.encode(buildBackupJson(txs, _clock())));
        await folder.write(uri, tempName, bytes); // 1) file sementara
        if (_disposed) return;
        await folder.write(uri, fileName, bytes); // 2) ganti file utama
        if (_disposed) return;
        try {
          await folder.delete(uri, tempName);
        } catch (_) {}
        if (_disposed) return;
        lastSuccess = _clock();
        lastError = null;
        notice = null;
      }
    } on BackupAccessLost {
      if (_disposed) return;
      lastError = 'Akses folder backup hilang. Pilih ulang folder di Pengaturan.';
    } catch (_) {
      if (_disposed) return;
      lastError = 'Backup otomatis gagal. Data transaksi tetap tersimpan.';
    }
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    service.removeListener(_onChange);
    for (final c in _idle) {
      if (!c.isCompleted) c.complete();
    }
    _idle.clear();
    super.dispose();
  }
}

/// Penjelasan sebelum pemilihan folder (dipakai di Beranda dan Pengaturan).
const autoBackupExplanation =
    'Finanza menyimpan cadangan otomatis ke satu file "finanza_auto_backup.json" '
    'setiap ada perubahan transaksi.\n\n'
    'Pilih (atau buat) folder "Finanza" di penyimpanan internal. '
    'Akses hanya diminta sekali. Tanpa izin penyimpanan luas.';

String chooseFolderMessage(ChooseFolderResult r) => switch (r) {
      ChooseFolderResult.enabled => 'Backup otomatis aktif.',
      ChooseFolderResult.cancelled =>
        'Backup otomatis belum diaktifkan. Bisa diaktifkan di Pengaturan.',
      ChooseFolderResult.failed => 'Folder tidak dapat dipilih. Coba lagi.',
    };
