import 'dart:typed_data';

import 'package:saf/saf.dart';

/// Akses folder backup otomatis hilang (izin dicabut / folder dihapus).
class BackupAccessLost implements Exception {
  const BackupAccessLost();
  @override
  String toString() => 'Akses folder backup hilang.';
}

/// Penyimpanan folder backup otomatis (Android: Storage Access Framework).
abstract class BackupFolder {
  /// Pemilih folder (sekali). Mengembalikan URI folder "Finanza", null = batal.
  Future<String?> pickFolder();
  Future<bool> exists(String folderUri, String name);
  Future<void> write(String folderUri, String name, Uint8List bytes);
  Future<void> delete(String folderUri, String name);
}

/// Implementasi nyata memakai SAF: izin folder disimpan permanen oleh Android,
/// jadi pemilihan folder cukup satu kali. Tanpa izin penyimpanan luas.
class SafBackupFolder implements BackupFolder {
  final Saf _saf = Saf();

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on SafPermissionException {
      throw const BackupAccessLost();
    } on SafNotFoundException {
      throw const BackupAccessLost();
    }
  }

  @override
  Future<String?> pickFolder() async {
    final dir = await _saf.pickDirectory(); // izin tulis + permanen
    if (dir == null) return null;
    if (dir.name == 'Finanza') return dir.uri;
    final sub = await _saf.mkdirp(dir.uri, ['Finanza']); // buat folder Finanza
    return sub.uri;
  }

  @override
  Future<bool> exists(String folderUri, String name) =>
      _guard(() async => (await _saf.child(folderUri, [name])) != null);

  @override
  Future<void> write(String folderUri, String name, Uint8List bytes) =>
      _guard(() async {
        await _saf.writeFileBytes(folderUri, name, 'application/json', bytes,
            overwrite: true);
      });

  @override
  Future<void> delete(String folderUri, String name) => _guard(() async {
        final f = await _saf.child(folderUri, [name]);
        if (f != null) await _saf.delete(f.uri);
      });
}
