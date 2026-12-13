import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:xingzhi/core/database/app_database.dart';
import 'package:xingzhi/domain/backup_rules.dart';
import 'package:xingzhi/domain/models.dart';

// Desktop SQLite has no Android CursorWindow. Inspect the actual result rows
// crossing the database boundary, not just the size of the decoded object.
class _Probe extends Fake implements DatabaseExecutor {
  _Probe(this.db);

  final DatabaseExecutor db;
  int queries = 0;
  final chunks = <Uint8List>[];

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) async {
    queries++;
    final rows = await db.rawQuery(sql, arguments);
    for (final row in rows) {
      chunks.add(row.values.single as Uint8List);
    }
    return rows;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final db = AppDatabase.instance;
  setUp(() async {
    final dir = await Directory.systemTemp.createTemp('xingzhi-planner-');
    addTearDown(() async {
      await db.close();
      await dir.delete(recursive: true);
    });
    await databaseFactory.setDatabasesPath(dir.path);
    expect(await db.loadPlanner(), readPlanner(null));
  });

  test('属性：分片整数倍前后无丢字节，跨片 UTF-8 字符按原值重组', () async {
    const size = 256 * 1024;
    final sql = await db.database;
    Future<void> check(String raw) async {
      await sql.insert('planner', {
        'id': 1,
        'data': raw,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      final probe = _Probe(sql);
      expect(await db.loadPlanner(executor: probe), jsonDecode(raw));
      expect(probe.queries, 1);
      final bytes = utf8.encode(raw);
      expect(probe.chunks, hasLength((bytes.length + size - 1) ~/ size));
      for (final (i, chunk) in probe.chunks.indexed) {
        final end = ((i + 1) * size).clamp(0, bytes.length);
        final expected = Uint8List.sublistView(bytes, i * size, end);
        expect(
          listEquals(chunk, expected),
          isTrue,
          reason: '${bytes.length} bytes, chunk $i',
        );
      }
    }

    // JSON whitespace controls byte offsets without invalid oversized fields.
    const prefix = '{"dates":[{"id":"1","title":"';
    const suffix =
        '","date":"2028-02-29","pinned":false,"remind":false}],"sessions":[],"timer":null}';
    for (final n in [1, 2, 3]) {
      const json = '${prefix}a$suffix';
      for (final delta in [-1, 0, 1]) {
        await check('${' ' * (n * size + delta - json.length)}$json');
      }
    }
    for (final ch in ['é', '山', '🐼']) {
      for (var split = 1; split < utf8.encode(ch).length; split++) {
        final pad = ' ' * (size - prefix.length - split);
        await check('$pad$prefix$ch$suffix');
      }
    }
  });

  test('属性：大备份恢复后重启，单次查询按小行读回跨分片的中文与 emoji', () async {
    final backup = HabitBackup(
      habits: const [],
      events: const [],
      reminders: const [],
      preferences: const Preferences(),
      exportedAt: DateTime(2026).millisecondsSinceEpoch,
      planner: {
        'dates': List.generate(
          10000,
          (i) => {
            'id': '${'📚' * (52 - i % 16)}倒数日${i.toString().padLeft(4, '0')}',
            'title': '阅读🎋' * 10,
            'date': '2028-02-29',
            'pinned': false,
            'remind': false,
          },
        ),
      },
    );
    final snapshot = decodeBackup(encodeBackup(backup));
    await db.importBackup(snapshot);
    await db.close();

    final probe = _Probe(await db.database);
    final restored = await db.loadPlanner(executor: probe);
    expect(probe.queries, 1);
    final sizes = probe.chunks.map((chunk) => chunk.length);
    expect(sizes.reduce((a, b) => a + b), greaterThan(3 * 1024 * 1024));
    expect(sizes, everyElement(inInclusiveRange(1, 256 * 1024)));
    expect(probe.chunks.any((chunk) => chunk.first & 0xc0 == 0x80), isTrue);
    expect(restored, snapshot.planner);
  });
}
