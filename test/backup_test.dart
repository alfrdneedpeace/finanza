import 'dart:convert';
import 'dart:typed_data';

import 'package:finanza/database/app_database.dart';
import 'package:finanza/models/transaction.dart';
import 'package:finanza/screens/settings_screen.dart';
import 'package:finanza/services/backup_service.dart';
import 'package:finanza/services/transaction_service.dart';
import 'package:finanza/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fake_service.dart';

Tx tx(int id, TxType type, int amount, String cat, String date, {String? note}) =>
    Tx(
      id: id,
      type: type,
      amount: amount,
      category: cat,
      note: note,
      date: DateTime.parse(date),
      createdAt: DateTime.fromMillisecondsSinceEpoch(1766000000000 + id),
    );

Map<String, dynamic> decode(String json) =>
    jsonDecode(json) as Map<String, dynamic>;

void main() {
  group('buildBackupJson', () {
    final now = DateTime.utc(2026, 12, 19, 10, 30);
    final txs = [
      tx(3, TxType.expense, 2000, 'Hiburan', '2026-12-10'),
      tx(2, TxType.expense, 5000, 'Makan & Minum', '2026-12-10', note: 'nasi'),
      tx(1, TxType.income, 100000, 'Gaji', '2026-12-01'),
    ];

    test('metadata: format, versi, waktu pencadangan, jumlah', () {
      final d = decode(buildBackupJson(txs, now));
      expect(d['format'], 'finanza-backup');
      expect(d['version'], 1);
      expect(d['app'], 'Finanza');
      expect(d['exported_at'], '2026-12-19T10:30:00.000Z');
      expect(d['transaction_count'], 3);
    });

    test('setiap transaksi memuat semua field yang diminta', () {
      final list = decode(buildBackupJson(txs, now))['transactions'] as List;
      expect(list.length, 3);
      final e = list[1] as Map<String, dynamic>;
      expect(e.keys.toSet(),
          {'id', 'type', 'amount', 'category', 'note', 'date', 'created_at'});
      expect(e['id'], 2);
      expect(e['type'], 'expense');
      expect(e['amount'], 5000);
      expect(e['category'], 'Makan & Minum');
      expect(e['note'], 'nasi');
      expect(e['date'], '2026-12-10');
      expect(e['created_at'], 1766000000002);
      expect((list[2] as Map)['note'], isNull); // catatan opsional
    });

    test('kompatibel dengan Restore: bisa dibaca kembali memakai Tx.fromMap', () {
      final list = decode(buildBackupJson(txs, now))['transactions'] as List;
      final back = [
        for (final e in list) Tx.fromMap(Map<String, Object?>.from(e as Map))
      ];
      for (var i = 0; i < txs.length; i++) {
        expect(back[i].id, txs[i].id);
        expect(back[i].type, txs[i].type);
        expect(back[i].amount, txs[i].amount);
        expect(back[i].category, txs[i].category);
        expect(back[i].note, txs[i].note);
        expect(back[i].date, txs[i].date);
        expect(back[i].createdAt, txs[i].createdAt);
      }
    });

    test('data kosong tetap menghasilkan backup valid', () {
      final d = decode(buildBackupJson([], now));
      expect(d['transaction_count'], 0);
      expect(d['transactions'], isEmpty);
    });

    test('nominal besar tidak kehilangan presisi', () {
      final d = decode(buildBackupJson(
          [tx(1, TxType.income, 999999999999, 'Gaji', '2026-12-01')], now));
      expect(((d['transactions'] as List).first as Map)['amount'], 999999999999);
    });
  });

  test('nama file: finanza_backup_YYYY-MM-DD.json', () {
    expect(backupFileName(DateTime(2026, 12, 19, 23, 59)),
        'finanza_backup_2026-12-19.json');
    expect(backupFileName(DateTime(2026, 1, 5)), 'finanza_backup_2026-01-05.json');
  });

  group('SQLite', () {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    late Database db;
    late TransactionService svc;

    setUp(() async {
      db = await AppDatabase.open(inMemoryDatabasePath);
      svc = TransactionService(db);
    });
    tearDown(() => db.close());

    test('backup hanya membaca: data dan saldo tidak berubah', () async {
      await svc.add(
          type: TxType.income,
          amount: 100000,
          category: 'Gaji',
          date: DateTime(2026, 12, 1));
      await svc.add(
          type: TxType.expense,
          amount: 5000,
          category: 'Hiburan',
          note: 'film',
          date: DateTime(2026, 12, 2));
      final before = [for (final t in await svc.all()) {'id': t.id, ...t.toMap()}];
      final balance = await svc.balance();
      var notified = 0;
      svc.addListener(() => notified++);

      final json = buildBackupJson(await svc.all(), DateTime.now());

      expect([for (final t in await svc.all()) {'id': t.id, ...t.toMap()}], before);
      expect(await svc.balance(), balance);
      expect(notified, 0);
      expect(decode(json)['transactions'], before);
    });
  });

  group('Pengaturan > Backup Data', () {
    Future<void> pump(
      WidgetTester t,
      MemoryService s,
      BackupSaver saver,
    ) async {
      await t.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SettingsScreen(
            mode: ValueNotifier(ThemeMode.system),
            onChanged: (_) {},
            service: s,
            saveBackup: saver,
          ),
        ),
      ));
    }

    Future<void> tapBackup(WidgetTester t) async {
      await t.ensureVisible(find.byKey(const Key('backup-tile')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('backup-tile')));
      await t.pumpAndSettle();
    }

    MemoryService seeded() => MemoryService()
      ..seed(TxType.income, 100000, 'Gaji', DateTime(2026, 12, 1))
      ..seed(TxType.expense, 5000, 'Makan & Minum', DateTime(2026, 12, 10),
          note: 'nasi');

    testWidgets('berhasil: nama file, isi JSON, dan notifikasi', (t) async {
      final s = seeded();
      String? name;
      Uint8List? bytes;
      await pump(t, s, (n, b) async {
        name = n;
        bytes = b;
        return '/storage/emulated/0/Download/$n';
      });
      var notified = 0;
      s.addListener(() => notified++);

      await tapBackup(t);

      expect(name, backupFileName(DateTime.now()));
      final d = decode(utf8.decode(bytes!));
      expect(d['transaction_count'], 2);
      expect(d['format'], 'finanza-backup');
      expect(find.text('Backup berhasil disimpan.'), findsOneWidget);
      // hanya membaca
      expect(s.txs.length, 2);
      expect(notified, 0);
    });

    testWidgets('dibatalkan pengguna: tanpa notifikasi', (t) async {
      await pump(t, seeded(), (n, b) async => null);
      await tapBackup(t);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('gagal: notifikasi gagal', (t) async {
      await pump(t, seeded(), (n, b) async => throw Exception('disk penuh'));
      await tapBackup(t);
      expect(find.text('Backup gagal. Coba lagi.'), findsOneWidget);
      expect(find.text('Backup berhasil disimpan.'), findsNothing);
    });

    testWidgets('bagian Data tidak tampil tanpa service', (t) async {
      await t.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SettingsScreen(
              mode: ValueNotifier(ThemeMode.system), onChanged: (_) {}),
        ),
      ));
      expect(find.byKey(const Key('backup-tile')), findsNothing);
      expect(find.text('Data'), findsNothing);
    });
  });
}
