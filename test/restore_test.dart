import 'dart:convert';
import 'dart:typed_data';

import 'package:finanza/database/app_database.dart';
import 'package:finanza/main.dart';
import 'package:finanza/models/transaction.dart';
import 'package:finanza/screens/settings_screen.dart';
import 'package:finanza/services/auto_backup.dart';
import 'package:finanza/services/backup_folder.dart';
import 'package:finanza/services/backup_service.dart';
import 'package:finanza/services/format.dart';
import 'package:finanza/services/restore_service.dart';
import 'package:finanza/services/transaction_service.dart';
import 'package:finanza/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fake_service.dart';

Tx mk(int id, TxType type, int amount, String cat, String date, {String? note}) =>
    Tx(
      id: id,
      type: type,
      amount: amount,
      category: cat,
      note: note,
      date: DateTime.parse(date),
      createdAt: DateTime.fromMillisecondsSinceEpoch(1766000000000 + id),
    );

final now = DateTime.utc(2026, 12, 19, 10, 30);
final base = [
  mk(3, TxType.expense, 2000, 'Hiburan', '2026-12-10'),
  mk(2, TxType.expense, 5000, 'Makan & Minum', '2026-12-10', note: 'nasi'),
  mk(1, TxType.income, 100000, 'Gaji', '2026-12-01'),
];

Map<String, dynamic> decoded() =>
    jsonDecode(buildBackupJson(base, now)) as Map<String, dynamic>;

String mutate(void Function(Map<String, dynamic> m) f) {
  final m = decoded();
  f(m);
  return jsonEncode(m);
}

Map<String, dynamic> txAt(Map<String, dynamic> m, int i) =>
    (m['transactions'] as List)[i] as Map<String, dynamic>;

BackupFormatException? failure(String source) {
  try {
    parseBackup(source);
  } on BackupFormatException catch (e) {
    return e;
  }
  return null;
}

Uint8List bytesOf(String s) => Uint8List.fromList(utf8.encode(s));

class MemFolder implements BackupFolder {
  final files = <String, String>{};
  @override
  Future<String?> pickFolder() async => 'content://mem/Finanza';
  @override
  Future<bool> exists(String uri, String name) async => files.containsKey(name);
  @override
  Future<void> write(String uri, String name, Uint8List b) async =>
      files[name] = utf8.decode(b);
  @override
  Future<void> delete(String uri, String name) async => files.remove(name);
}

class FailingRestore extends MemoryService {
  @override
  Future<void> replaceAll(List<Tx> list) async => throw Exception('db');
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUp(() => themeMode.value = ThemeMode.system);
  tearDown(() => themeMode.value = ThemeMode.system);

  group('parseBackup: file valid', () {
    test('backup manual (Stage 6.2) dibaca utuh', () {
      final d = parseBackup(buildBackupJson(base, now));
      expect(d.version, 1);
      expect(d.exportedAt, now.toLocal());
      expect(d.transactions.length, 3);
      for (var i = 0; i < base.length; i++) {
        final a = d.transactions[i], b = base[i];
        expect((a.id, a.type, a.amount, a.category, a.note, a.date, a.createdAt),
            (b.id, b.type, b.amount, b.category, b.note, b.date, b.createdAt));
      }
    });

    test('daftar kosong valid; nominal batas atas valid', () {
      expect(parseBackup(buildBackupJson([], now)).transactions, isEmpty);
      final big = [mk(1, TxType.income, 999999999999, 'Gaji', '2026-12-01')];
      expect(parseBackup(buildBackupJson(big, now)).transactions.first.amount,
          999999999999);
    });
  });

  group('parseBackup: file rusak / tidak valid ditolak', () {
    final cases = <String, (String, String)>{
      'bukan JSON': ('{rusak', 'JSON'),
      'bukan objek': ('[]', 'struktur'),
      'format salah': (mutate((m) => m['format'] = 'lain'), 'bukan file backup Finanza'),
      'versi 2': (mutate((m) => m['version'] = 2), 'versi format 2 tidak didukung'),
      'versi 0': (mutate((m) => m['version'] = 0), 'versi format 0 tidak didukung'),
      'versi teks': (mutate((m) => m['version'] = '1'), 'versi format tidak ditemukan'),
      'versi hilang': (mutate((m) => m.remove('version')), 'versi format tidak ditemukan'),
      'tanggal backup hilang': (mutate((m) => m.remove('exported_at')), 'tanggal backup'),
      'tanggal backup ngawur': (mutate((m) => m['exported_at'] = 'kemarin'), 'tanggal backup'),
      'transaksi bukan list': (mutate((m) => m['transactions'] = 'x'), 'daftar transaksi'),
      'jumlah tidak cocok': (mutate((m) => m['transaction_count'] = 9), 'jumlah transaksi'),
      'elemen bukan objek': (mutate((m) => (m['transactions'] as List)[0] = 5), 'format salah'),
      'id nol': (mutate((m) => txAt(m, 0)['id'] = 0), 'ID harus'),
      'id teks': (mutate((m) => txAt(m, 0)['id'] = '3'), 'ID harus'),
      'id ganda': (mutate((m) => txAt(m, 1)['id'] = 3), 'ganda'),
      'jenis salah': (mutate((m) => txAt(m, 0)['type'] = 'transfer'), 'jenis'),
      'nominal nol': (mutate((m) => txAt(m, 0)['amount'] = 0), 'nominal'),
      'nominal negatif': (mutate((m) => txAt(m, 0)['amount'] = -5), 'nominal'),
      'nominal desimal': (mutate((m) => txAt(m, 0)['amount'] = 5.5), 'nominal'),
      'nominal teks': (mutate((m) => txAt(m, 0)['amount'] = '100'), 'nominal'),
      'nominal terlalu besar': (mutate((m) => txAt(m, 0)['amount'] = 1000000000000), 'nominal'),
      'kategori kosong': (mutate((m) => txAt(m, 0)['category'] = '  '), 'kategori'),
      'catatan bukan teks': (mutate((m) => txAt(m, 0)['note'] = 5), 'catatan'),
      'tanggal tidak ada': (mutate((m) => txAt(m, 0)['date'] = '2026-02-30'), 'tidak ada di kalender'),
      'format tanggal salah': (mutate((m) => txAt(m, 0)['date'] = '19-12-2026'), 'YYYY-MM-DD'),
      'tanggal null': (mutate((m) => txAt(m, 0)['date'] = null), 'YYYY-MM-DD'),
      'waktu dibuat negatif': (mutate((m) => txAt(m, 0)['created_at'] = -1), 'waktu pembuatan'),
      'saldo negatif': (mutate((m) => txAt(m, 2)['amount'] = 1), 'saldo negatif'),
    };
    for (final e in cases.entries) {
      test(e.key, () {
        final err = failure(e.value.$1);
        expect(err, isNotNull);
        expect(err!.message, contains(e.value.$2));
      });
    }
  });

  group('replaceAll (SQLite)', () {
    late Database db;
    late TransactionService svc;

    setUp(() async {
      db = await AppDatabase.open(inMemoryDatabasePath);
      svc = TransactionService(db);
      await svc.add(
          type: TxType.income,
          amount: 7777,
          category: 'Bonus',
          date: DateTime(2026, 11, 1));
      await svc.add(
          type: TxType.expense,
          amount: 777,
          category: 'Rokok',
          date: DateTime(2026, 11, 2));
    });
    tearDown(() => db.close());

    List<(int?, int, String)> snap(List<Tx> l) =>
        [for (final t in l) (t.id, t.amount, t.category)];

    test('data lama diganti isi backup; ID dan waktu dibuat dipertahankan',
        () async {
      await svc.replaceAll(base);
      final now = await svc.all();
      expect(now.length, 3);
      expect(now.map((t) => t.id).toSet(), {1, 2, 3});
      expect(snap(now),
          [(3, 2000, 'Hiburan'), (2, 5000, 'Makan & Minum'), (1, 100000, 'Gaji')]);
      expect((await svc.get(2))!.note, 'nasi');
      expect((await svc.get(1))!.createdAt, base.last.createdAt);
      expect(await svc.balance(), 93000);
    });

    test('tanpa duplikasi saat restore diulang', () async {
      await svc.replaceAll(base);
      await svc.replaceAll(base);
      expect((await svc.all()).length, 3);
    });

    test('ID baru sesudah restore tidak bentrok', () async {
      await svc.replaceAll([
        mk(5, TxType.income, 1000, 'Gaji', '2026-12-01'),
        mk(9, TxType.income, 1000, 'Gaji', '2026-12-02'),
      ]);
      final id = await svc.add(
          type: TxType.income,
          amount: 1,
          category: 'Gaji',
          date: DateTime(2026, 12, 3));
      expect(id, greaterThan(9));
      expect((await svc.all()).map((t) => t.id).toSet().length, 3);
    });

    test('atomik: ID ganda -> gagal, data lama utuh, tanpa notifikasi', () async {
      final before = snap(await svc.all());
      var notified = 0;
      svc.addListener(() => notified++);
      await expectLater(
          svc.replaceAll([
            mk(1, TxType.income, 1000, 'Gaji', '2026-12-01'),
            mk(1, TxType.income, 2000, 'Gaji', '2026-12-02'),
          ]),
          throwsA(anything));
      expect(snap(await svc.all()), before);
      expect(await svc.balance(), 7000);
      expect(notified, 0);
    });

    test('saldo negatif ditolak, data lama utuh', () async {
      final before = snap(await svc.all());
      await expectLater(
          svc.replaceAll([mk(1, TxType.expense, 1, 'Hiburan', '2026-12-01')]),
          throwsA(isA<InsufficientBalanceException>()));
      expect(snap(await svc.all()), before);
    });

    test('restore daftar kosong mengosongkan data; listener dipanggil sekali',
        () async {
      var notified = 0;
      svc.addListener(() => notified++);
      await svc.replaceAll([]);
      expect(await svc.all(), isEmpty);
      expect(await svc.balance(), 0);
      expect(notified, 1);
    });

    test('round trip: backup -> ubah data -> restore = data awal', () async {
      final original = snap(await svc.all());
      final json = buildBackupJson(await svc.all(), DateTime.now());
      await svc.add(
          type: TxType.income,
          amount: 50,
          category: 'Gaji',
          date: DateTime(2026, 12, 5));
      await svc.replaceAll(parseBackup(json).transactions);
      expect(snap(await svc.all()), original);
    });

    test('Automatic Backup berikutnya memakai data hasil restore', () async {
      final folder = MemFolder();
      final cfg = BackupConfigStore('/tmp/finanza_tidak_ada.json')
        ..folderUri = 'content://mem/Finanza';
      final ab = AutoBackup(service: svc, config: cfg, folder: folder);
      await svc.replaceAll(base);
      await ab.whenIdle();
      final d = jsonDecode(folder.files[AutoBackup.fileName]!) as Map<String, dynamic>;
      expect((d['transactions'] as List).map((e) => (e as Map)['id']).toSet(),
          {1, 2, 3});
      // dan file otomatis itu sendiri bisa di-restore
      expect(parseBackup(folder.files[AutoBackup.fileName]!).transactions.length, 3);
      ab.dispose();
    });
  });

  group('Pengaturan > Restore Manual', () {
    Future<void> pump(WidgetTester t, MemoryService s, RestorePicker p) =>
        t.pumpWidget(MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SettingsScreen(
              mode: ValueNotifier(ThemeMode.system),
              onChanged: (_) {},
              service: s,
              pickRestoreFile: p,
            ),
          ),
        ));

    Future<void> tapRestore(WidgetTester t) async {
      await t.ensureVisible(find.byKey(const Key('restore-tile')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('restore-tile')));
      await t.pumpAndSettle();
    }

    MemoryService old() => MemoryService()
      ..seed(TxType.income, 777, 'Bonus', DateTime(2026, 11, 1));

    Future<Uint8List?> good() async => bytesOf(buildBackupJson(base, now));

    testWidgets('menu tepat di bawah Backup Manual', (t) async {
      await pump(t, old(), good);
      final backup = t.getTopLeft(find.byKey(const Key('backup-tile'))).dy;
      final restore = t.getTopLeft(find.byKey(const Key('restore-tile'))).dy;
      expect(find.text('Restore Manual'), findsOneWidget);
      expect(restore, greaterThan(backup));
      expect(restore - backup, lessThan(120)); // bersebelahan
    });

    testWidgets('file valid: ringkasan, konfirmasi, lalu data diganti', (t) async {
      final s = old();
      await pump(t, s, good);
      await tapRestore(t);
      expect(find.text('Restore Data?'), findsOneWidget);
      expect(find.textContaining('Jumlah transaksi: 3'), findsOneWidget);
      expect(find.textContaining(tanggalPendek(now.toLocal())), findsOneWidget);
      expect(s.txs.length, 1); // belum berubah sebelum konfirmasi

      await t.tap(find.byKey(const Key('confirm-restore')));
      await t.pumpAndSettle();
      expect(s.txs.map((x) => x.id).toList(), [3, 2, 1]);
      expect(find.text('Restore berhasil: 3 transaksi dipulihkan.'), findsOneWidget);
    });

    testWidgets('batal di dialog: data tidak berubah', (t) async {
      final s = old();
      await pump(t, s, good);
      await tapRestore(t);
      await t.tap(find.byKey(const Key('cancel-restore')));
      await t.pumpAndSettle();
      expect(s.txs.length, 1);
      expect(s.txs.first.amount, 777);
      expect(find.textContaining('Restore berhasil'), findsNothing);
    });

    testWidgets('batal di pemilih file: tanpa dialog, tanpa perubahan', (t) async {
      final s = old();
      await pump(t, s, () async => null);
      await tapRestore(t);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(s.txs.length, 1);
    });

    final bad = <String, (Uint8List, String)>{
      'JSON rusak': (bytesOf('{rusak'), 'File backup tidak valid: bukan file JSON yang valid.'),
      'versi tidak didukung': (
        bytesOf(mutate((m) => m['version'] = 2)),
        'versi format 2 tidak didukung'
      ),
      'bukan teks UTF-8': (
        Uint8List.fromList([0xFF, 0xFE, 0xFA]),
        'File backup tidak valid: isi file bukan teks yang benar.'
      ),
      'saldo negatif': (
        bytesOf(mutate((m) => txAt(m, 2)['amount'] = 1)),
        'saldo negatif'
      ),
    };
    for (final e in bad.entries) {
      testWidgets('file tidak valid (${e.key}): ditolak, database utuh', (t) async {
        final s = old();
        await pump(t, s, () async => e.value.$1);
        await tapRestore(t);
        expect(find.textContaining(e.value.$2), findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);
        expect(s.txs.length, 1);
        expect(s.txs.first.amount, 777);
      });
    }

    testWidgets('pemilih melempar error: pesan jelas, database utuh', (t) async {
      final s = old();
      await pump(t, s, () async => throw const BackupFormatException('pilih file backup berformat .json.'));
      await tapRestore(t);
      expect(find.textContaining('pilih file backup berformat .json.'), findsOneWidget);
      expect(s.txs.length, 1);
    });

    testWidgets('restore gagal di database: pesan gagal, data lama utuh', (t) async {
      final s = FailingRestore()
        ..seed(TxType.income, 777, 'Bonus', DateTime(2026, 11, 1));
      await pump(t, s, good);
      await tapRestore(t);
      await t.tap(find.byKey(const Key('confirm-restore')));
      await t.pumpAndSettle();
      expect(find.text('Restore gagal. Data lama tidak berubah.'), findsOneWidget);
      expect(s.txs.length, 1);
    });
  });

  testWidgets('setelah restore: Beranda, Transaksi, dan Statistik diperbarui',
      (t) async {
    final s = MemoryService()
      ..seed(TxType.income, 777, 'Bonus', DateTime(2026, 11, 1));
    await t.pumpWidget(FinanzaApp(
      service: s,
      pickRestore: () async => bytesOf(buildBackupJson(base, now)),
    ));
    await t.pumpAndSettle();
    expect(find.text('Rp777'), findsWidgets); // saldo lama

    await t.tap(find.text('Pengaturan'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('restore-tile')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('restore-tile')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('confirm-restore')));
    await t.pumpAndSettle();

    await t.tap(find.text('Transaksi')); // riwayat
    await t.pumpAndSettle();
    expect(find.text('nasi'), findsOneWidget);
    expect(find.text('-Rp5.000'), findsOneWidget);
    expect(find.text('+Rp777'), findsNothing);

    await t.tap(find.text('Beranda'));
    await t.pumpAndSettle();
    expect(find.text('Rp93.000'), findsWidgets); // saldo baru
    expect(find.text('Rp777'), findsNothing);

    await t.ensureVisible(find.byKey(const Key('btn-stats')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('btn-stats')));
    await t.pumpAndSettle();
    expect(find.text('3'), findsOneWidget); // jumlah transaksi di Statistik
  });
}
