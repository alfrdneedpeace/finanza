import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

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
