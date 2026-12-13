import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:xingzhi/app/app_state.dart';
import 'package:xingzhi/core/database/app_database.dart';
import 'package:xingzhi/domain/models.dart';
import 'package:xingzhi/domain/cycle.dart';
import 'package:xingzhi/domain/backup_rules.dart';

import 'silent_notifications.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  late Directory directory;
  late AppState state;
  late SilentNotifications notifications;
  final db = AppDatabase.instance;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('xingzhi-db-test-');
    await databaseFactory.setDatabasesPath(directory.path);
    notifications = SilentNotifications();
    state = AppState(database: db, notifications: notifications);
    await state.initialize();
    expect(state.errorMessage, isNull);
  });

  tearDown(() async {
    state.dispose();
    await db.close();
    await directory.delete(recursive: true);
  });

  Future<Habit> createGoal() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await state.createHabit(
      habit: Habit(
        name: '阅读',
        type: HabitType.goal,
        period: PeriodType.daily,
        target: 1,
        createdAt: now,
        updatedAt: now,
      ),
    );
    return state.habits.single;
  }

  test('连续切页立即更新选中项，写入结束后不回跳', () async {
    final seen = <AppTab>[];
    state.addListener(() => seen.add(state.preferences.selectedTab));
    final writes = [
      state.selectTab(AppTab.stats),
      state.selectTab(AppTab.profile),
      state.selectTab(AppTab.profile),
    ];
    final immediate = seen.toList();
    await Future.wait(writes);
    expect(immediate, [AppTab.stats, AppTab.profile]);
    expect(seen, immediate);
    expect((await db.loadPreferences()).selectedTab, AppTab.profile);
  });

  test('新装 Android 默认纯白浅色，iOS 仍跟随系统', () async {
    final previous = debugDefaultTargetPlatformOverride;
    addTearDown(() => debugDefaultTargetPlatformOverride = previous);
    for (final (platform, mode) in [
      (TargetPlatform.android, XingzhiThemePreference.light),
      (TargetPlatform.iOS, XingzhiThemePreference.system),
    ]) {
      await db.close();
      await databaseFactory.deleteDatabase('${directory.path}/xingzhi.db');
      debugDefaultTargetPlatformOverride = platform;
      await state.initialize();
      expect(state.errorMessage, isNull);
      expect(state.preferences.palette, PandaPalette.white);
      expect(state.preferences.themeMode, mode);
    }
  });

  test('连续选色立即生效且去重，重启保留最后颜色、深色模式和页面', () async {
    await state.setTheme(XingzhiThemePreference.dark);
    final seen = <PandaPalette>[];
    void observe() => seen.add(state.preferences.palette);
    state.addListener(observe);
    final writes = [
      state.setPalette(PandaPalette.white),
      state.setPalette(PandaPalette.sky),
      state.setPalette(PandaPalette.rose),
      state.setPalette(PandaPalette.rose),
    ];
    expect(seen, [PandaPalette.sky, PandaPalette.rose]);
    await Future.wait(writes);
    expect(seen, [PandaPalette.sky, PandaPalette.rose]);
    state.removeListener(observe);
    expect((await db.loadPreferences()).palette, PandaPalette.rose);
    await state.selectTab(AppTab.stats);
    await db.close();
    await state.initialize();
    expect(state.errorMessage, isNull);
    expect(state.preferences.palette, PandaPalette.rose);
    expect(state.preferences.themeMode, XingzhiThemePreference.dark);
    expect(state.preferences.selectedTab, AppTab.stats);
  });

  test('属性：连续外观写入失败时只保留最后成功值，切页和重启保持一致', () async {
    final options = PandaPalette.values;
    for (final mode in XingzhiThemePreference.values) {
      for (var mask = 0; mask < 8; mask++) {
        final sql = await db.database;
        await state.setTheme(mode);
        await state.setPalette(options.first);
        final blocked = [
          for (var i = 0; i < 3; i++)
            if ((mask >> i).isOdd) "'${options[i + 1].name}'",
        ];
        await sql.execute("""
          CREATE TRIGGER reject_appearance BEFORE INSERT ON preferences
          WHEN NEW.palette IN (${blocked.join(',')})
          BEGIN SELECT RAISE(ABORT, 'disk full'); END
        """);
        var expected = options.first;
        final writes = <Future<void>>[];
        for (var i = 0; i < 3; i++) {
          final value = options[i + 1];
          final save = state.setPalette(value);
          if ((mask >> i).isOdd) {
            writes.add(expectLater(save, throwsA(isA<DatabaseException>())));
          } else {
            expected = value;
            writes.add(save);
          }
        }
        await Future.wait(writes);
        await sql.execute('DROP TRIGGER reject_appearance');
        expect(state.preferences.palette, expected, reason: 'mask $mask');
        await state.selectTab(mask.isEven ? AppTab.stats : AppTab.home);
        await db.close();
        await state.initialize();
        expect(state.errorMessage, isNull);
        expect(state.preferences.palette, expected);
        expect(state.preferences.themeMode, mode);
        expect(
          state.preferences.selectedTab,
          mask.isEven ? AppTab.stats : AppTab.home,
        );
      }
    }
  });

  test('连续切换外观均写入失败时回到已保存的主题，切页不会把失败值写回', () async {
    final sql = await db.database;
    await state.setTheme(XingzhiThemePreference.light);
    await state.setPalette(PandaPalette.sky);
    await sql.execute('''
      CREATE TRIGGER reject_appearance BEFORE INSERT ON preferences
      BEGIN SELECT RAISE(ABORT, 'disk full'); END
    ''');
    await Future.wait([
      for (final write in [
        state.setTheme(XingzhiThemePreference.dark),
        state.setPalette(PandaPalette.rose),
        state.setPalette(PandaPalette.apricot),
      ])
        expectLater(write, throwsA(isA<DatabaseException>())),
    ]);
    expect(state.preferences.themeMode, XingzhiThemePreference.light);
    expect(state.preferences.palette, PandaPalette.sky);
    await sql.execute('DROP TRIGGER reject_appearance');
    await state.selectTab(AppTab.stats);
    final saved = await db.loadPreferences();
    expect(saved.themeMode, XingzhiThemePreference.light);
    expect(saved.palette, PandaPalette.sky);
    expect(saved.selectedTab, AppTab.stats);
  });

  test('属性：恢复后新习惯首次可见时切换页面，用户选择与导入外观都保留', () async {
    await createGoal();
    await state.setPalette(PandaPalette.sunrise);
    final backup = state.backup;
    await state.markQuoteShown();
    final quoteDay = state.preferences.lastQuoteShownDate;
    for (final restore in [true, false]) {
      for (final tab in [AppTab.stats, AppTab.profile, AppTab.focus]) {
        await state.setPalette(PandaPalette.apricot);
        await state.selectTab(AppTab.home);
        final count = state.habits.length;
        late Future<void> saved;
        void switchOnImport() {
          if (state.habits.length == count) return;
          state.removeListener(switchOnImport);
          saved = state.selectTab(tab);
        }

        state.addListener(switchOnImport);
        await state.restoreBackup(backup, restorePreferences: restore);
        await saved;
        await db.close();
        await state.initialize();
        expect(state.errorMessage, isNull);
        expect(state.preferences.selectedTab, tab);
        expect(state.preferences.lastQuoteShownDate, quoteDay);
        expect(
          state.preferences.palette,
          restore ? PandaPalette.sunrise : PandaPalette.apricot,
        );
      }
    }
  });

  test('只有选择恢复偏好时才替换本机配色，无法识别的数据库值回退纯白', () async {
    await state.setPalette(PandaPalette.sunrise);
    final snapshot = decodeBackup(encodeBackup(state.backup));
    await state.setPalette(PandaPalette.apricot);
    await state.restoreBackup(snapshot);
    expect(state.preferences.palette, PandaPalette.apricot);
    await state.restoreBackup(snapshot, restorePreferences: true);
    expect(state.preferences.palette, PandaPalette.sunrise);
    final sql = await db.database;
    await sql.update('preferences', {'palette': 'future'}, where: 'id = 1');
    expect((await db.loadPreferences()).palette, PandaPalette.white);
  });

  test('快速连续提交不会让目标超过次数上限', () async {
    final habit = await createGoal();
    final results = await Future.wait([
      state.record(habit),
      state.record(habit),
      state.record(habit),
    ]);
    expect(results.where((item) => item).length, 1);
    expect((await db.loadEvents()).length, 1);
  });

  test('不能写入未来日期的打卡', () async {
    final habit = await createGoal();
    await expectLater(
      state.record(
        habit,
        localNow: DateTime.now().add(const Duration(days: 1)),
      ),
      throwsArgumentError,
    );
    expect(await db.loadEvents(), isEmpty);
  });

  Future<Habit> historicHabit({
    HabitType type = HabitType.goal,
    int target = 2,
  }) async {
    final now = DateTime.now();
    final created = DateTime(
      now.year,
      now.month,
      now.day - 10,
    ).millisecondsSinceEpoch;
    await db.insertHabit(
      Habit(
        name: '历史习惯',
        type: type,
        period: PeriodType.daily,
        target: target,
        createdAt: created,
        updatedAt: created,
      ),
    );
    await state.initialize();
    return state.habits.single;
  }

  final today = dateOnly(DateTime.now());
  final start = DateTime(today.year, today.month, today.day - 1, 12);
  Future<void> focus(
    Habit habit,
    String id, {
    String mode = 'quick',
    int goal = 0,
  }) => state.updatePlanner({
    'op': 'start',
    'id': id,
    'seconds': 300,
    'mode': mode,
    'habitId': habit.id,
    'goalMinutes': goal,
  }, localNow: start);
  Future<void> settle(String id) =>
      state.updatePlanner({'op': 'settle', 'id': id});

  test('计时与流水在同一事务写入，回滚后跨天重启仅补记原定时刻一次', () async {
    final habit = await historicHabit();
    await focus(habit, 'retry');
    final sql = await db.database;
    await sql.execute(
      "CREATE TRIGGER fail BEFORE INSERT ON planner BEGIN SELECT RAISE(ABORT,'rollback'); END",
    );
    await expectLater(settle('retry'), throwsA(isA<DatabaseException>()));
    expect(await db.loadEvents(), isEmpty);
    expect((await db.loadPlanner())['timer']['id'], 'retry');
    await sql.execute('DROP TRIGGER fail');
    await db.close();
    await state.initialize();
    expect(state.errorMessage, isNull);
    expect(state.events.single.localDate, dateKeyLocal(start));
    expect(
      state.events.single.occurredAtEpochMillis,
      start.millisecondsSinceEpoch + 300000,
    );
    expect(state.planner['sessions'].single['recorded'], isTrue);
    expect(state.planner['timer'], isNull);
    expect(await state.undo(habit, localNow: start), isTrue);
    await state.refreshNotifications();
    await settle('retry');
    expect(await db.loadEvents(), isEmpty);
  });

  test('反复并发结算每轮一次，同日累计满足分钟数才打卡，达到目标不超记', () async {
    final habit = await historicHabit();
    for (var n = 1; n <= 7; n++) {
      await focus(habit, 'r$n', goal: 10);
      await Future.wait([for (var i = 0; i < n; i++) settle('r$n')]);
      final sessions = state.planner['sessions'] as List;
      expect(sessions, hasLength(n));
      expect(sessions.last['recorded'], n == 2 || n == 4);
      expect(await db.loadEvents(), hasLength((n ~/ 2).clamp(0, habit.target)));
    }
  });

  test('休息、非计划日、归档或已删除的关联目标均不打卡', () async {
    final habit = await historicHabit();
    await focus(habit, 'break', mode: 'break');
    await settle('break');
    await state.updateHabit(
      habit: habit.copyWith(weekdays: [start.weekday % 7 + 1]),
    );
    await focus(habit, 'off');
    await settle('off');
    await state.updateHabit(habit: habit);
    await focus(habit, 'pause');
    await state.setArchived(habit, true);
    await settle('pause');
    await state.setArchived(habit, false);
    await focus(habit, 'delete');
    await state.deleteHabit(habit);
    await settle('delete');
    final history =
        decodeBackup(encodeBackup(state.backup)).planner['sessions'] as List;
    expect(history, hasLength(4));
    expect(
      history.every(
        (row) => row['habitId'] == null && row['recorded'] == false,
      ),
      isTrue,
    );
    expect(await db.loadEvents(), isEmpty);
  });

  test('导入重映射历史目标，保留本机正在进行的计时，不重复打卡', () async {
    final habit = await historicHabit();
    await focus(habit, 'first');
    await settle('first');
    await focus(habit, 'active');
    await state.restoreBackup(decodeBackup(encodeBackup(state.backup)));
    final sessions = state.planner['sessions'] as List;
    expect(
      sessions.map((row) => row['habitId']),
      state.habits.map((h) => h.id),
    );
    expect(sessions.map((row) => row['id']).toSet(), hasLength(2));
    expect(state.planner['timer']['id'], 'active');
    await state.refreshNotifications();
    expect(state.events, hasLength(3));
    expect(state.events.where((e) => e.habitId == habit.id), hasLength(2));
  });

  test('补记与备注保存后可重新加载，删除单条只影响该记录', () async {
    final habit = await historicHabit();
    final today = DateTime.now();
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    expect(await state.recordForDate(habit, yesterday, note: '补记阅读'), isTrue);
    final event = state.events.single;
    expect(event.localDate, dateKeyLocal(yesterday));
    await state.updateEventNote(event, '读完一章');
    expect((await db.loadEvents()).single.note, '读完一章');
    expect(await state.recordForDate(habit, yesterday), isTrue);
    expect(await state.recordForDate(habit, yesterday), isFalse);
    await state.deleteHistoryEvent(event);
    expect(state.events.length, 1);
    expect(state.events.single.id, isNot(event.id));
  });

  test('同一习惯提交期间的重复点击只写入一次，完成后仍可再次记录', () async {
    final habit = await historicHabit(target: 3);
    final results = await Future.wait([
      state.record(habit),
      state.record(habit),
      state.record(habit),
    ]);
    expect(results.where((item) => item).length, 1);
    expect(state.events.length, 1);
    expect(await state.record(habit), isTrue);
    expect(state.events.length, 2);
  });

  test('历史补記不会触发当前临界通知', () async {
    final habit = await historicHabit(type: HabitType.quota, target: 3);
    final today = DateTime.now();
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    await state.recordForDate(habit, yesterday);
    await state.recordForDate(habit, yesterday);
    expect(notifications.warnings, 0);
    await state.record(habit);
    await state.record(habit);
    expect(notifications.warnings, 1);
    await state.undo(habit);
    await state.record(habit);
    expect(notifications.warnings, 1);
  });

  test('归档停止打卡，恢复保留记录与排序', () async {
    final habit = await createGoal();
    await state.record(habit);
    await state.setArchived(habit, true);
    expect(state.activeHabits, isEmpty);
    await expectLater(state.record(habit), throwsStateError);
    await state.setArchived(habit, false);
    expect(state.activeHabits.length, 1);
    expect(state.events.length, 1);
  });

  test('备份恢复追加映射ID且保留当前数据，验证失败无部分写入', () async {
    final habit = await createGoal();
    await state.record(habit);
    final snapshot = state.backup;
    await state.restoreBackup(snapshot);
    expect(state.habits.length, 2);
    expect(state.events.length, 2);
    expect(state.habits.map((item) => item.id).toSet().length, 2);
    expect(state.events.map((item) => item.habitId).toSet().length, 2);
    final invalid = HabitBackup(
      habits: snapshot.habits,
      events: snapshot.events,
      reminders: [Reminder(id: 99, habitId: habit.id!, minuteOfDay: -1)],
      preferences: snapshot.preferences,
      exportedAt: snapshot.exportedAt,
    );
    await expectLater(state.restoreBackup(invalid), throwsFormatException);
    expect((await db.loadHabits()).length, 2);
    expect((await db.loadEvents()).length, 2);
  });

  test('v2归档习惯迁移后恢复、重新启动及改名仍保留暂停区间', () async {
    final habit = await historicHabit();
    final today = DateTime.now();
    final archived = DateTime(today.year, today.month, today.day - 3);
    final database = await db.database;
    await database.update(
      'habit',
      {'archivedAt': archived.millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [habit.id],
    );
    await database.execute('ALTER TABLE preferences DROP COLUMN palette');
    await database.execute('ALTER TABLE habit DROP COLUMN iconId');
    await database.execute('ALTER TABLE habit DROP COLUMN pausedPeriods');
    await database.setVersion(2);
    await db.close();
    await state.initialize();
    expect(state.errorMessage, isNull);
    expect(
      state.habits.single.pausedPeriods.single.start,
      dateKeyLocal(archived),
    );
    expect(state.habits.single.pausedPeriods.single.end, isNull);
    await state.setArchived(state.habits.single, false);
    await state.updateHabit(habit: habit.copyWith(name: '恢复后改名'));
    await db.close();
    await state.initialize();
    final pause = state.habits.single.pausedPeriods.single;
    expect(pause.start, dateKeyLocal(archived));
    expect(pause.end, dateKeyLocal(today));
    await expectLater(
      state.recordForDate(state.habits.single, archived),
      throwsArgumentError,
    );
    expect(await state.record(state.habits.single), isTrue);
    await state.restoreBackup(decodeBackup(encodeBackup(state.backup)));
    expect(state.habits.last.pausedPeriods.single.toJson(), pause.toJson());
  });

  test('导入事务中途外键失败时回滚习惯和记录', () async {
    final habit = await createGoal();
    await state.record(habit);
    final snapshot = state.backup;
    final invalid = HabitBackup(
      habits: snapshot.habits,
      events: snapshot.events,
      reminders: [Reminder(id: 99, habitId: habit.id!, minuteOfDay: -1)],
      preferences: snapshot.preferences,
      exportedAt: snapshot.exportedAt,
    );
    await expectLater(
      db.importBackup(invalid),
      throwsA(isA<DatabaseException>()),
    );
    expect((await db.loadHabits()).length, 1);
    expect((await db.loadEvents()).length, 1);
  });

  test('从真实v1数据库升级保留流水和提醒，并回填本地日期', () async {
    await db.close();
    final path = '${directory.path}/xingzhi.db';
    await databaseFactory.deleteDatabase(path);
    final legacy = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (database, version) async {
          await database.execute(
            'CREATE TABLE habit (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, type TEXT NOT NULL, period TEXT NOT NULL, target INTEGER NOT NULL, colorToken TEXT NOT NULL, thresholdMode TEXT NOT NULL, fixedThreshold INTEGER, lastWarnedCycleKey TEXT, createdAt INTEGER NOT NULL, updatedAt INTEGER NOT NULL)',
          );
          await database.execute(
            'CREATE TABLE habit_event (id INTEGER PRIMARY KEY AUTOINCREMENT, habitId INTEGER NOT NULL REFERENCES habit(id) ON DELETE CASCADE, occurredAtEpochMillis INTEGER NOT NULL, cycleKey TEXT NOT NULL)',
          );
          await database.execute(
            'CREATE TABLE reminder (id INTEGER PRIMARY KEY AUTOINCREMENT, habitId INTEGER NOT NULL REFERENCES habit(id) ON DELETE CASCADE, minuteOfDay INTEGER NOT NULL, enabled INTEGER NOT NULL)',
          );
          await database.execute(
            'CREATE TABLE preferences (id INTEGER PRIMARY KEY, themeMode TEXT NOT NULL, lastQuoteShownDate TEXT, selectedTab TEXT NOT NULL)',
          );
        },
      ),
    );
    final timestamp = DateTime.utc(2026, 10, 13, 23).millisecondsSinceEpoch;
    await legacy.insert('habit', {
      'id': 3,
      'name': '旧数据',
      'type': 'goal',
      'period': 'daily',
      'target': 1,
      'colorToken': 'blue',
      'thresholdMode': 'auto',
      'createdAt': timestamp,
      'updatedAt': timestamp,
    });
    await legacy.insert('habit_event', {
      'id': 7,
      'habitId': 3,
      'occurredAtEpochMillis': timestamp,
      'cycleKey': '2026-10-13',
    });
    await legacy.insert('reminder', {
      'id': 8,
      'habitId': 3,
      'minuteOfDay': 540,
      'enabled': 1,
    });
    await legacy.insert('preferences', {
      'id': 1,
      'themeMode': 'dark',
      'selectedTab': 'home',
    });
    await legacy.close();
    await state.initialize();
    expect(state.errorMessage, isNull);
    expect(await (await db.database).getVersion(), 6);
    expect(state.preferences.palette, PandaPalette.white);
    expect(state.habits.single.iconId, isNull);
    expect(state.habits.single.id, 3);
    expect(state.habits.single.weekdays, [1, 2, 3, 4, 5, 6, 7]);
    expect(state.events.single.localDate, '2026-10-13');
    expect(state.events.single.note, '');
    expect(state.reminders.single.id, 8);
    expect(state.preferences.themeMode, XingzhiThemePreference.dark);
  });
}
