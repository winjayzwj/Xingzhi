import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:xingzhi/app/app_state.dart';
import 'package:xingzhi/app/glisse_app.dart';
import 'package:xingzhi/core/database/app_database.dart';
import 'package:xingzhi/domain/backup_rules.dart';
import 'package:xingzhi/domain/cycle.dart';
import 'package:xingzhi/domain/models.dart';

import 'silent_notifications.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  final db = AppDatabase.instance;
  late AppState state;
  late SilentNotifications alerts;

  setUp(() async {
    final dir = await Directory.systemTemp.createTemp('xingzhi-property-');
    await databaseFactory.setDatabasesPath(dir.path);
    alerts = SilentNotifications();
    state = AppState(notifications: alerts);
    addTearDown(() async {
      state.dispose();
      await db.close();
      await dir.delete(recursive: true);
    });
    await state.initialize();
    expect(state.errorMessage, isNull);
  });

  Future<Habit> create(HabitType type, PeriodType period, int target) async {
    final id = await state.createHabit(
      habit: Habit(
        name: '$type $period',
        type: type,
        period: period,
        target: target,
        createdAt: 0,
        updatedAt: 0,
      ),
      newReminders: [Reminder(habitId: 0, minuteOfDay: target)],
    );
    return state.habits.singleWhere((h) => h.id == id);
  }

  test('属性：交错写入后内存、历史索引和真实 SQLite 一致，旧备份不随写入改变', () async {
    final random = Random(12013);
    final habits = [
      for (final p in PeriodType.values) await create(HabitType.quota, p, 4),
    ];
    final now = DateTime.now();
    for (var step = 0; step < 32; step++) {
      final snapshot = state.backup;
      final original = encodeBackup(snapshot);
      final pending = <Future<void>>[];
      for (final h in habits..shuffle(random)) {
        final rows = state.events.where((e) => e.habitId == h.id).toList();
        final op = rows.isEmpty ? 0 : random.nextInt(5);
        final e = rows.isEmpty ? null : rows[random.nextInt(rows.length)];
        pending.add(switch (op) {
          1 => state.updateEventNote(e!, '  备注 $step  '),
          2 => state.deleteHistoryEvent(e!),
          3 => state.undo(h),
          _ => state.record(h),
        });
        if (step.isEven) await pending.last;
      }
      await Future.wait(pending);
      expect(encodeBackup(snapshot), original);
      final rows = await db.loadEvents();
      final actual = state.events;
      expect(actual.map((e) => e.id), orderedEquals(rows.map((e) => e.id)));
      for (final (i, e) in rows.indexed) {
        expect(actual[i].habitId, e.habitId);
        expect(actual[i].note, e.note);
        expect(actual[i].localDate, e.localDate);
      }
      for (final h in habits) {
        final cycle = cycleKeyFor(h.period, now);
        expect(
          state.history.count(h, now),
          rows.where((e) => e.habitId == h.id && e.cycleKey == cycle).length,
        );
      }
      expect(
        state.history.onDay(now).map((e) => e.id),
        rows.where((e) => e.localDate == dateKeyLocal(now)).map((e) => e.id),
      );
      if (step % 8 == 7) {
        await db.close();
        await state.initialize();
        expect(state.errorMessage, isNull);
        expect(state.events.map((e) => e.id), rows.map((e) => e.id));
      }
    }
  });

  test('属性：并发删除同一条历史只有一次成功，事务回滚不发布虚假记录', () async {
    final habit = await create(HabitType.quota, PeriodType.daily, 4);
    for (var n = 2; n <= 6; n++) {
      final sql = await db.database;
      await sql.execute(
        '''CREATE TRIGGER block_record BEFORE INSERT ON habit_event
        BEGIN SELECT RAISE(ABORT, 'rollback'); END''',
      );
      await expectLater(state.record(habit), throwsA(isA<DatabaseException>()));
      await sql.execute('DROP TRIGGER block_record');
      expect(state.events, isEmpty);
      expect(await state.record(habit), isTrue);
      final e = state.events.single;
      final results = await Future.wait(
        List.generate(n, (_) async {
          try {
            await state.deleteHistoryEvent(e);
            return true;
          } on StateError {
            return false;
          }
        }),
      );
      expect(results.where((success) => success), hasLength(1));
      expect(state.events, isEmpty);
      expect(await db.loadEvents(), isEmpty);
    }
  });

  test('每次并发打卡和撤销的成功数都等于实际变更量', () async {
    for (final period in PeriodType.values) {
      for (final type in HabitType.values) {
        final habit = await create(type, period, 3);
        for (var n = 2; n <= 5; n++) {
          final results = await Future.wait(
            List.generate(n, (_) => state.record(habit)),
          );
          final capped = type == HabitType.goal && n == 5;
          expect(results.where((ok) => ok).length, capped ? 0 : 1);
        }
        final before = await db.loadEventsForHabit(habit.id!);
        expect(before.length, type == HabitType.goal ? 3 : 4);
        final undone = await Future.wait(
          List.generate(5, (_) => state.undo(habit)),
        );
        final after = await db.loadEventsForHabit(habit.id!);
        expect(
          undone.where((ok) => ok).length,
          before.length - after.length,
          reason: '$type $period',
        );
        expect(undone, contains(true));
      }
    }
  });

  test('目标调低到已有次数以下时保留历史，后续不能再新增', () async {
    for (final period in PeriodType.values) {
      final habit = await create(HabitType.goal, period, 3);
      await state.record(habit);
      await state.record(habit);
      await state.updateHabit(habit: habit.copyWith(target: 1));
      expect(await state.record(habit), isFalse);
      expect(await db.loadEventsForHabit(habit.id!), hasLength(2));
    }
  });

  test('今日记录带备注或显式日期都应跨阈值只提示一次', () async {
    for (var target = 2; target <= 6; target++) {
      final habit = await create(HabitType.quota, PeriodType.daily, target);
      final bridge = GlisseBridge(state);
      final before = alerts.warnings;
      final crossing = target - (target / 5).ceil();
      for (var i = 0; i < crossing; i++) {
        expect(
          await bridge.execute('record', {
            'id': habit.id,
            'date': dateKeyLocal(DateTime.now()),
            'note': '第 $i 次',
          }),
          isTrue,
        );
      }
      expect(alerts.warnings - before, 1);
      await state.undo(habit);
      await state.record(habit);
      expect(alerts.warnings - before, 1);
    }
  });

  for (final version in [1, 2, 3, 4, 5]) {
    test('v$version 数据升级后保留周期、本地日期、暂停、提醒及记录关联', () async {
      final sql = await db.database;
      final today = dateOnly(DateTime.now());
      final archive = DateTime(today.year, today.month, today.day - 8);
      for (final period in PeriodType.values) {
        final habit = await create(HabitType.goal, period, 1);
        await sql.update(
          'habit',
          {
            'createdAt': 1,
            if (version >= 5) 'iconId': 'piano',
            if (version == 2) 'archivedAt': archive.millisecondsSinceEpoch,
          },
          where: 'id=?',
          whereArgs: [habit.id],
        );
        for (var i = 10; i < 90; i += 7) {
          final day = DateTime(today.year, today.month, today.day - i);
          await sql.insert('habit_event', {
            'habitId': habit.id,
            'cycleKey': cycleKeyFor(period, day),
            'occurredAtEpochMillis': day.millisecondsSinceEpoch,
            'localDate': dateKeyLocal(day),
          });
        }
      }
      final before = await db.loadEvents();
      // Rebuild the historical column set in this test's temporary SQLite file.
      await state.setTheme(XingzhiThemePreference.system);
      await state.selectTab(AppTab.focus);
      await sql.execute('ALTER TABLE preferences DROP COLUMN palette');
      if (version < 5) {
        await sql.execute('ALTER TABLE habit DROP COLUMN iconId');
      }
      if (version < 4) await sql.execute('DROP TABLE planner');
      if (version < 3) {
        await sql.execute('ALTER TABLE habit DROP COLUMN pausedPeriods');
      }
      if (version == 1) {
        for (final column in ['weekdays', 'archivedAt', 'sortOrder']) {
          await sql.execute('ALTER TABLE habit DROP COLUMN $column');
        }
        for (final column in ['note', 'localDate']) {
          await sql.execute('ALTER TABLE habit_event DROP COLUMN $column');
        }
      }
      await sql.setVersion(version);
      await db.close();
      await state.initialize();
      expect(state.errorMessage, isNull);
      expect(state.preferences.palette, PandaPalette.white);
      expect(state.preferences.themeMode, XingzhiThemePreference.system);
      expect(state.preferences.selectedTab, AppTab.focus);
      await state.setPalette(PandaPalette.sky);
      Object key(HabitEvent e) => (e.id, e.habitId, e.localDate, e.cycleKey);
      expect(state.events.map(key), unorderedEquals(before.map(key)));
      for (final habit in state.habits) {
        expect(habit.iconId, version >= 5 ? 'piano' : null);
        expect(
          state.reminders.where((r) => r.habitId == habit.id),
          hasLength(1),
        );
        if (version == 2) {
          expect(habit.pausedPeriods.single.start, dateKeyLocal(archive));
          await state.setArchived(habit, false);
        }
      }
      await db.close();
      await state.initialize();
      expect(state.preferences.palette, PandaPalette.sky);
      expect(state.events.map(key), unorderedEquals(before.map(key)));
      for (final habit in state.habits) {
        if (version == 2) {
          expect(habit.pausedPeriods.single.end, dateKeyLocal(today));
        }
      }
    });
  }

  test('追加导入保留关联，任意提醒约束失败时整次回滚', () async {
    for (final period in PeriodType.values) {
      await state.record(await create(HabitType.goal, period, 1));
    }
    final original = state.backup;
    for (final invalid in [-1, 1440, 1441, 65536]) {
      final corrupt = HabitBackup(
        habits: original.habits,
        events: original.events,
        exportedAt: original.exportedAt,
        preferences: original.preferences,
        reminders: [
          ...original.reminders,
          Reminder(habitId: original.habits.last.id!, minuteOfDay: invalid),
        ],
      );
      await expectLater(state.restoreBackup(corrupt), throwsFormatException);
      await expectLater(
        db.importBackup(corrupt),
        throwsA(isA<DatabaseException>()),
      );
      expect(await db.loadHabits(), hasLength(original.habits.length));
      expect(await db.loadEvents(), hasLength(original.events.length));
      expect(await db.loadReminders(), hasLength(original.reminders.length));
    }
    await state.restoreBackup(original);
    await db.close();
    await state.initialize();
    expect(state.habits, hasLength(2 * original.habits.length));
    for (final habit in state.habits) {
      expect(
        state.events.singleWhere((e) => e.habitId == habit.id).cycleKey,
        original.events
            .singleWhere(
              (e) =>
                  e.habitId ==
                  original.habits
                      .singleWhere((h) => h.period == habit.period)
                      .id,
            )
            .cycleKey,
      );
      expect(state.reminders.where((r) => r.habitId == habit.id), hasLength(1));
    }
  });
}
