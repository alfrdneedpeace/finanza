import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// Simpan lewat pemilih lokasi Android (Storage Access Framework).
/// Mengembalikan null jika pengguna membatalkan.
Future<String?> saveWithPicker(String fileName, Uint8List bytes) =>
    FilePicker.saveFile(
      dialogTitle: 'Simpan backup Finanza',
      fileName: fileName,
      bytes: bytes,
    );
