import 'package:finanza/services/file_saver.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('savedLocation', () {
    test('file:// -> path file biasa', () {
      expect(savedLocation(Uri.file('/storage/emulated/0/Download/finanza_backup_2026-12-19.json')),
          '/storage/emulated/0/Download/finanza_backup_2026-12-19.json');
    });

    test('content:// (Android) -> URI utuh sebagai teks, tanpa error', () {
      const raw =
          'content://com.android.providers.downloads.documents/document/msf%3A1234';
      final s = savedLocation(Uri.parse(raw));
      expect(s, raw);
      expect(s, isNotEmpty);
    });
  });
}
