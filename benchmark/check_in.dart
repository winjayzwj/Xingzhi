// Run only in a separate Android benchmark application (see docs/verification.md).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:xingzhi/android/stats.dart';
import 'package:sqflite/sqflite.dart';
import 'package:xingzhi/app/app_state.dart';
import 'package:xingzhi/core/database/app_database.dart';
import 'package:xingzhi/core/notifications/notification_service.dart';
import 'package:xingzhi/domain/cycle.dart';
import 'package:xingzhi/domain/models.dart';

class _Silent implements NotificationService {
  @override
  Future<PermissionCapability> getCapability() async =>
      PermissionCapability.unavailable;
  @override
  Future<void> sync({
    required List<ActiveReminder> activeReminders,
    Map<String, dynamic> planner = const {},
  }) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void _check(bool ok) {
  if (!ok) throw StateError('unexpected database or in-memory result');
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final tab = ValueNotifier<AppState?>(null);
  runApp(
    MaterialApp(
      home: Scaffold(
        body: ValueListenableBuilder<AppState?>(
          valueListenable: tab,
          builder: (_, data, _) =>
              data == null ? const SizedBox() : StatsPage(state: data),
        ),
      ),
    ),
  );
  final tmp = await Directory.systemTemp.createTemp('habit-benchmark-');
  final db = AppDatabase.instance;
  try {
    await databaseFactory.setDatabasesPath(tmp.path);
    final sql = await db.database;
    _check(sql.path.startsWith(tmp.path));
    final now = DateTime.now();
    for (final (habits, days) in [(5, 21), (10, 365), (50, 730)]) {
      final size = habits * days;
      final first = now.subtract(Duration(days: days));
      await sql.transaction((txn) async {
        await txn.delete('habit');
        for (var h = 1; h <= habits; h++) {
          await txn.insert('habit', {
            'id': h,
            'name': '阅读$h',
            'type': 'goal',
            'period': 'daily',
            'target': 1,
            'createdAt': first.millisecondsSinceEpoch,
            'updatedAt': first.millisecondsSinceEpoch,
          });
        }
        for (var d = 0; d < days; d += 32) {
          final batch = txn.batch();
          for (var i = d; i < d + 32 && i < days; i++) {
            final day = DateTime(first.year, first.month, first.day + i, 12);
            final key = dateKeyLocal(day);
            for (var h = 1; h <= habits; h++) {
              batch.insert('habit_event', {
                'habitId': h,
                'occurredAtEpochMillis': day.millisecondsSinceEpoch,
                'cycleKey': key,
                'localDate': key,
                'note': '读书笔记 $i',
              });
            }
          }
          await batch.commit(noResult: true);
        }
      });
      final state = AppState(notifications: _Silent());
      await state.initialize();
      _check(state.errorMessage == null && state.events.length == size);
      final h = state.habits.first;
      final samples = <String, List<int>>{};
      for (int i = -2; i < 9; i++) {
        Future<void> time(
          String name,
          Future<void> Function() operation,
        ) async {
          final clock = Stopwatch()..start();
          await operation();
          if (i >= 0) (samples[name] ??= []).add(clock.elapsedMicroseconds);
        }

        await time(
          'record',
          () async => _check(await state.record(h, localNow: now)),
        );
        final event = state.events.last;
        _check(
          event.localDate == dateKeyLocal(now) &&
              state.events.length == size + 1,
        );
        await time('note', () => state.updateEventNote(event, '笔记 $i'));
        _check(state.events.last.note == '笔记 $i');
        final rows = await db.loadEventsForHabit(
          h.id!,
          cycleKey: dateKeyLocal(now),
        );
        _check(rows.single.id == event.id && rows.single.note == '笔记 $i');
        await time(
          'undo',
          () async => _check(await state.undo(h, localNow: now)),
        );
        _check(
          state.events.length == size &&
              (await db.loadEventsForHabit(
                h.id!,
                cycleKey: dateKeyLocal(now),
              )).isEmpty,
        );
      }
      _check((await db.loadEvents()).length == size);
      for (var i = 0; i < 11; i++) {
        tab.value = state;
        await WidgetsBinding.instance.endOfFrame;
        tab.value = null;
        await WidgetsBinding.instance.endOfFrame;
      }
      state.dispose();
      samples.forEach(
        (name, us) => debugPrint('XH_BENCH $size $name ${us.join(",")}'),
      );
    }
    debugPrint('XH_BENCH DONE');
  } catch (e) {
    debugPrint('XH_BENCH ERROR $e');
    rethrow;
  } finally {
    await db.close();
    await tmp.delete(recursive: true);
  }
}
