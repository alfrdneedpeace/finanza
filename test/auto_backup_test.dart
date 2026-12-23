import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:finanza/database/app_database.dart';
import 'package:finanza/main.dart';
import 'package:finanza/models/transaction.dart';
import 'package:finanza/services/auto_backup.dart';
import 'package:finanza/services/backup_folder.dart';
import 'package:finanza/services/backup_service.dart';
import 'package:finanza/services/transaction_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fake_service.dart';

const folderUri = 'content://fake/Finanza';

class FakeFolder implements BackupFolder {
  final files = <String, String>{};
  bool failWrites = false;
  bool failAccess = false;
  bool pickThrows = false;
  String? picked = folderUri;
  int writes = 0;
  Duration delay = Duration.zero;

  @override
  Future<String?> pickFolder() async {
    if (pickThrows) throw Exception('picker');
    return picked;
  }

  @override
  Future<bool> exists(String uri, String name) async => files.containsKey(name);

  @override
  Future<void> write(String uri, String name, Uint8List bytes) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (failAccess) throw const BackupAccessLost();
    if (failWrites) throw Exception('disk penuh');
    writes++;
    files[name] = utf8.decode(bytes);
  }

  @override
  Future<void> delete(String uri, String name) async => files.remove(name);
}

BackupConfigStore config({String? uri = folderUri, bool prompted = true}) {
  final dir = Directory.systemTemp.createTempSync('finanza_cfg');
  addTearDown(() => dir.deleteSync(recursive: true));
  final c = BackupConfigStore('${dir.path}/cfg.json')
    ..folderUri = uri
    ..prompted = prompted;
  c.save();
  return c;
}

Map<String, dynamic> decode(String s) => jsonDecode(s) as Map<String, dynamic>;
List txsOf(FakeFolder f) =>
    decode(f.files[AutoBackup.fileName]!)['transactions'] as List;

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('AutoBackup (SQLite)', () {
    late Database db;
    late TransactionService svc;
    late FakeFolder folder;
    late AutoBackup ab;

    setUp(() async {
      db = await AppDatabase.open(inMemoryDatabasePath);
      svc = TransactionService(db);
      folder = FakeFolder();
      ab = AutoBackup(service: svc, config: config(), folder: folder);
    });
    tearDown(() async {
      ab.dispose();
      await db.close();
    });

    Future<int> add(TxType t, int amount, {String date = '2026-12-01'}) =>
        svc.add(
            type: t,
            amount: amount,
            category: t == TxType.income ? 'Gaji' : 'Hiburan',
            date: DateTime.parse(date));

    test('tambah transaksi -> backup berisi transaksi', () async {
      await add(TxType.income, 100000);
      await ab.whenIdle();
      final t = txsOf(folder);
      expect(t.length, 1);
      expect((t.first as Map)['amount'], 100000);
      expect(ab.lastSuccess, isNotNull);
      expect(ab.lastError, isNull);
    });

    test('edit transaksi -> backup diperbarui', () async {
      final id = await add(TxType.income, 100000);
      await ab.whenIdle();
      await svc.update((await svc.get(id))!.copyWith(amount: 250000));
      await ab.whenIdle();
      expect((txsOf(folder).first as Map)['amount'], 250000);
    });

    test('hapus transaksi -> backup diperbarui', () async {
      await add(TxType.income, 100000);
      final exp = await add(TxType.expense, 5000);
      await ab.whenIdle();
      expect(txsOf(folder).length, 2);
      await svc.delete(exp);
      await ab.whenIdle();
      expect(txsOf(folder).length, 1);
    });

    test('selalu satu file bernama finanza_auto_backup.json', () async {
      await add(TxType.income, 100000);
      await add(TxType.expense, 1000);
      await ab.whenIdle();
      await add(TxType.expense, 2000);
      await ab.whenIdle();
      expect(folder.files.keys.toList(), ['finanza_auto_backup.json']);
      expect(AutoBackup.fileName, 'finanza_auto_backup.json');
    });

    test('backup gagal: file lama utuh, transaksi tetap, lalu pulih', () async {
      await add(TxType.income, 100000);
      await ab.whenIdle();
      final old = folder.files[AutoBackup.fileName]!;

      folder.failWrites = true;
      await add(TxType.expense, 1000); // tetap berhasil disimpan di database
      await ab.whenIdle();
      expect(folder.files[AutoBackup.fileName], old); // backup lama tidak rusak
      expect(ab.lastError, contains('Backup otomatis gagal'));
      expect((await svc.all()).length, 2);

      folder.failWrites = false;
      await add(TxType.expense, 2000);
      await ab.whenIdle();
      expect(txsOf(folder).length, 3);
      expect(ab.lastError, isNull);
    });

    test('akses folder hilang: pesan jelas, transaksi tetap', () async {
      folder.failAccess = true;
      await add(TxType.income, 100000);
      await ab.whenIdle();
      expect(ab.lastError, contains('Akses folder backup hilang'));
      expect((await svc.all()).length, 1);
    });

    test('perubahan beruntun: hasil akhir tidak tertinggal', () async {
      folder.delay = const Duration(milliseconds: 5);
      await add(TxType.income, 1000000);
      for (var i = 0; i < 6; i++) {
        await add(TxType.expense, 1000 + i);
      }
      await ab.whenIdle();
      expect(txsOf(folder).length, 7);
      expect(txsOf(folder).length, (await svc.all()).length);
    });

    test('isi backup sama dengan data dan bisa dibaca Tx.fromMap', () async {
      await add(TxType.income, 100000);
      await add(TxType.expense, 5000);
      await ab.whenIdle();
      final d = decode(folder.files[AutoBackup.fileName]!);
      expect(d['format'], backupFormat);
      expect(d['version'], backupVersion);
      final back = [
        for (final e in d['transactions'] as List)
          Tx.fromMap(Map<String, Object?>.from(e as Map))
      ];
      final now = await svc.all();
      expect(back.map((t) => t.id), now.map((t) => t.id));
      expect(back.map((t) => t.amount), now.map((t) => t.amount));
    });

    test('tanpa folder terpilih: tidak menulis apa pun', () async {
      final f = FakeFolder();
      final off = AutoBackup(
          service: svc, config: config(uri: null), folder: f);
      await add(TxType.income, 100000);
      await off.whenIdle();
      expect(f.writes, 0);
      expect(f.files, isEmpty);
      off.dispose();
    });

    test('data kosong tidak menimpa backup yang sudah ada', () async {
      final f = FakeFolder()..files[AutoBackup.fileName] = 'BACKUP-VALID';
      final b = AutoBackup(
          service: svc, config: config(uri: null), folder: f);
      expect(await b.chooseFolder(), ChooseFolderResult.enabled);
      await b.whenIdle();
      expect(f.files[AutoBackup.fileName], 'BACKUP-VALID');
      expect(b.notice, isNotNull);

      final id = await add(TxType.income, 1000);
      await b.whenIdle();
      expect(txsOf(f).length, 1); // ada data -> backup diperbarui
      final snapshot = f.files[AutoBackup.fileName];

      await svc.delete(id); // jadi kosong lagi -> backup lama dipertahankan
      await b.whenIdle();
      expect(f.files[AutoBackup.fileName], snapshot);
      b.dispose();
    });

    test('pilih folder: backup awal bila ada data; batal/gagal aman', () async {
      await add(TxType.income, 100000);
      final f = FakeFolder();
      final b = AutoBackup(
          service: svc, config: config(uri: null), folder: f);
      expect(b.configured, isFalse);

      f.picked = null;
      expect(await b.chooseFolder(), ChooseFolderResult.cancelled);
      expect(b.configured, isFalse);

      f.pickThrows = true;
      expect(await b.chooseFolder(), ChooseFolderResult.failed);
      expect(b.configured, isFalse);
      expect(b.lastError, isNotNull);

      f.pickThrows = false;
      f.picked = folderUri;
      expect(await b.chooseFolder(), ChooseFolderResult.enabled);
      await b.whenIdle();
      expect(txsOf(f).length, 1);
      expect(b.configured, isTrue);
      b.dispose();
    });

    test('pengaturan tersimpan (folder dan status ditawari)', () {
      final dir = Directory.systemTemp.createTempSync('finanza_cfg2');
      addTearDown(() => dir.deleteSync(recursive: true));
      final path = '${dir.path}/c.json';
      expect(BackupConfigStore(path).folderUri, isNull);
      final c = BackupConfigStore(path)
        ..folderUri = folderUri
        ..prompted = true;
      c.save();
      final again = BackupConfigStore(path); // seperti aplikasi dibuka lagi
      expect(again.folderUri, folderUri);
      expect(again.prompted, isTrue);
    });

    test('backup manual tidak berubah dan tidak bentrok dengan file otomatis', () {
      expect(backupFileName(DateTime(2026, 12, 19)),
          'finanza_backup_2026-12-19.json');
      expect(backupFileName(DateTime(2026, 12, 19)), isNot(AutoBackup.fileName));
    });
  });

  group('AutoBackup (UI)', () {
    setUp(() => themeMode.value = ThemeMode.system);
    tearDown(() => themeMode.value = ThemeMode.system);

    Future<int> addTo(MemoryService s, int amount, {bool income = true}) =>
        s.add(
            type: income ? TxType.income : TxType.expense,
            amount: amount,
            category: income ? 'Gaji' : 'Hiburan',
            date: DateTime(2026, 12, 1));

    testWidgets('tidak ada backup sebelum database siap', (t) async {
      final c = Completer<TransactionService>();
      final folder = FakeFolder();
      await t.pumpWidget(FinanzaBoot(
        store: ThemeStore('/tmp/tidak-dipakai'),
        open: () => c.future,
        backupConfig: config(),
        backupFolder: folder,
      ));
      await t.pump();
      expect(folder.writes, 0);
      expect(find.byType(MainShell), findsNothing);

      final s = MemoryService();
      c.complete(s);
      await t.pump();
      await t.pump();
      expect(find.byType(MainShell), findsOneWidget);
      expect(folder.writes, 0); // belum ada perubahan data

      unawaited(addTo(s, 5000));
      await t.pumpAndSettle();
      expect(folder.writes, greaterThan(0));
      expect(txsOf(folder).length, 1);
    });

    testWidgets('penggunaan pertama: tawaran folder, izin sekali', (t) async {
      final folder = FakeFolder();
      final cfg = config(uri: null, prompted: false);
      final ab = AutoBackup(service: MemoryService(), config: cfg, folder: folder);
      addTearDown(ab.dispose);
      await t.pumpWidget(FinanzaApp(service: ab.service, autoBackup: ab));
      await t.pumpAndSettle();
      expect(find.text('Aktifkan Backup Otomatis?'), findsOneWidget);

      await t.tap(find.byKey(const Key('setup-choose')));
      await t.pumpAndSettle();
      expect(cfg.folderUri, folderUri);
      expect(cfg.prompted, isTrue);
      expect(find.text('Backup otomatis aktif.'), findsOneWidget);

      // dibuka lagi: tidak menawarkan ulang
      final ab2 = AutoBackup(service: MemoryService(), config: cfg, folder: folder);
      addTearDown(ab2.dispose);
      expect(ab2.needsSetupPrompt, isFalse);
    });

    testWidgets('"Nanti": tidak ada folder, tidak ditawari lagi', (t) async {
      final cfg = config(uri: null, prompted: false);
      final ab = AutoBackup(
          service: MemoryService(), config: cfg, folder: FakeFolder());
      addTearDown(ab.dispose);
      await t.pumpWidget(FinanzaApp(service: ab.service, autoBackup: ab));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('setup-later')));
      await t.pumpAndSettle();
      expect(cfg.folderUri, isNull);
      expect(cfg.prompted, isTrue);
      expect(ab.configured, isFalse);
    });

    testWidgets('backup gagal ditampilkan jelas, transaksi tetap ada', (t) async {
      final s = MemoryService();
      final folder = FakeFolder()..failWrites = true;
      final ab = AutoBackup(service: s, config: config(), folder: folder);
      addTearDown(ab.dispose);
      await t.pumpWidget(FinanzaApp(service: s, autoBackup: ab));
      await t.pumpAndSettle();

      unawaited(addTo(s, 5000));
      await t.pumpAndSettle();
      expect(find.textContaining('Backup otomatis gagal'), findsOneWidget);
      expect(s.txs.length, 1);
    });

    testWidgets('Pengaturan menampilkan status dan memilih folder', (t) async {
      final folder = FakeFolder();
      final cfg = config(uri: null);
      final s = MemoryService();
      final ab = AutoBackup(service: s, config: cfg, folder: folder);
      addTearDown(ab.dispose);
      await t.pumpWidget(FinanzaApp(service: s, autoBackup: ab));
      await t.pumpAndSettle();
      await t.tap(find.text('Pengaturan')); // tab navigasi
      await t.pumpAndSettle();

      final tile = find.byKey(const Key('auto-backup-tile'));
      await t.ensureVisible(tile);
      await t.pumpAndSettle();
      expect(find.text('Belum aktif. Ketuk untuk memilih folder Finanza.'),
          findsOneWidget);

      await t.tap(tile);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('auto-choose')));
      await t.pumpAndSettle();
      expect(cfg.folderUri, folderUri);
      expect(find.text('Aktif. Menunggu perubahan data.'), findsOneWidget);
    });
  });
}
