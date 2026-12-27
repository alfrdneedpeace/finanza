import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import 'restore_service.dart';

/// Lokasi hasil simpan sebagai teks. file_picker 13 mengembalikan [Uri]:
/// `file://` (mis. desktop) atau `content://` (Android, Storage Access
/// Framework). `content://` tidak punya path file biasa, jadi disimpan utuh
/// sebagai teks URI.
String savedLocation(Uri uri) =>
    uri.scheme == 'file' ? uri.toFilePath() : uri.toString();

/// Simpan lewat pemilih lokasi Android (Storage Access Framework).
/// Mengembalikan null jika pengguna membatalkan; error dilempar ke pemanggil.
Future<String?> saveWithPicker(String fileName, Uint8List bytes) async {
  final uri = await FilePicker.saveFile(
    dialogTitle: 'Simpan backup Finanza',
    fileName: fileName,
    bytes: bytes,
  );
  return uri == null ? null : savedLocation(uri);
}

/// Pemilih file Android untuk Restore. Mengembalikan isi file, atau null jika
/// dibatalkan. Hanya file berekstensi .json yang diterima.
Future<Uint8List?> pickBackupBytes() async {
  final file = await FilePicker.pickFile();
  if (file == null) return null;
  if (!file.name.toLowerCase().endsWith('.json')) {
    throw const BackupFormatException('pilih file backup berformat .json.');
  }
  return file.readAsBytes();
}
