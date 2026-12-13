import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:sqflite/sqflite.dart';

import '../../domain/models.dart';
import '../../domain/backup_rules.dart';
import '../../domain/cycle.dart';
import '../../domain/habit_rules.dart';
import '../../domain/icon_catalog.dart';

class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  static const _version = 6;
  static const _plannerTable =
      'CREATE TABLE IF NOT EXISTS planner (id INTEGER PRIMARY KEY CHECK(id = 1), data TEXT NOT NULL)';
  Database? _database;

  Future<Database> get database async {
    final existing = _database;
    if (existing != null && existing.isOpen) return existing;
    final dir = await getDatabasesPath();
    final db = await openDatabase(
      '$dir/xingzhi.db',
      version: _version,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
    _database = db;
    return db;
  }

  Future<void> close() async {
    final db = _database;
    _database = null;
    if (db != null && db.isOpen) {
      await db.close();
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute(_plannerTable);
    await db.execute('''
CREATE TABLE habit (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  type TEXT NOT NULL CHECK(type IN ('goal','quota')),
  period TEXT NOT NULL CHECK(period IN ('daily','weekly','monthly','once')),
  target INTEGER NOT NULL CHECK(target > 0),
  colorToken TEXT NOT NULL DEFAULT 'blue',
  iconId TEXT,
  thresholdMode TEXT NOT NULL DEFAULT 'auto' CHECK(thresholdMode IN ('auto','fixed')),
  fixedThreshold INTEGER,
  lastWarnedCycleKey TEXT,
  weekdays TEXT NOT NULL DEFAULT '1,2,3,4,5,6,7',
  archivedAt INTEGER,
  pausedPeriods TEXT NOT NULL DEFAULT '[]',
  sortOrder INTEGER NOT NULL DEFAULT 0,
  createdAt INTEGER NOT NULL,
  updatedAt INTEGER NOT NULL
)
''');
    await db.execute('''
CREATE TABLE habit_event (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  habitId INTEGER NOT NULL REFERENCES habit(id) ON DELETE CASCADE,
  occurredAtEpochMillis INTEGER NOT NULL,
  cycleKey TEXT NOT NULL,
  note TEXT NOT NULL DEFAULT '',
  localDate TEXT
)
''');
    await db.execute(
      'CREATE INDEX idx_habit_event_cycle ON habit_event(habitId, cycleKey)',
    );
    await db.execute('''
CREATE TABLE reminder (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  habitId INTEGER NOT NULL REFERENCES habit(id) ON DELETE CASCADE,
  minuteOfDay INTEGER NOT NULL CHECK(minuteOfDay >= 0 AND minuteOfDay < 1440),
  enabled INTEGER NOT NULL DEFAULT 1
)
''');
    await db.execute('''
CREATE TABLE preferences (
  id INTEGER PRIMARY KEY CHECK(id = 1),
  themeMode TEXT NOT NULL DEFAULT 'system',
  palette TEXT NOT NULL DEFAULT 'white',
  lastQuoteShownDate TEXT,
  selectedTab TEXT NOT NULL DEFAULT 'home'
)
''');
    await db.insert('preferences', {
      'id': 1,
      if (defaultTargetPlatform == TargetPlatform.android) 'themeMode': 'light',
    });
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 1) {
      await _onCreate(db, newVersion);
      return;
    }
    if (oldVersion < 2) {
      await db.execute(
        "ALTER TABLE habit ADD COLUMN weekdays TEXT NOT NULL DEFAULT '1,2,3,4,5,6,7'",
      );
      await db.execute('ALTER TABLE habit ADD COLUMN archivedAt INTEGER');
      await db.execute(
        'ALTER TABLE habit ADD COLUMN sortOrder INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute(
        "ALTER TABLE habit_event ADD COLUMN note TEXT NOT NULL DEFAULT ''",
      );
      await db.execute('ALTER TABLE habit_event ADD COLUMN localDate TEXT');
      final batch = db.batch();
      for (final row in await db.query('habit_event')) {
        final event = _eventFromMap(row);
        batch.update(
          'habit_event',
          {'localDate': dateKeyLocal(eventLocalDate(event))},
          where: 'id = ?',
          whereArgs: [event.id],
        );
      }
      await batch.commit(noResult: true);
    }
    if (oldVersion < 3) {
      await db.execute(
        "ALTER TABLE habit ADD COLUMN pausedPeriods TEXT NOT NULL DEFAULT '[]'",
      );
      final batch = db.batch();
      final archivedHabits = await db.query(
        'habit',
        columns: ['id', 'archivedAt'],
        where: 'archivedAt IS NOT NULL',
      );
      for (final row in archivedHabits) {
        final day = dateKeyLocal(
          DateTime.fromMillisecondsSinceEpoch(row['archivedAt'] as int),
        );
        batch.update(
          'habit',
          {
            'pausedPeriods': jsonEncode([HabitPause(day)]),
          },
          where: 'id = ?',
          whereArgs: [row['id']],
        );
      }
      await batch.commit(noResult: true);
    }
    if (oldVersion < 4) await db.execute(_plannerTable);
    if (oldVersion < 5) {
      await db.execute('ALTER TABLE habit ADD COLUMN iconId TEXT');
    }
    if (oldVersion < 6) {
      await db.execute(
        "ALTER TABLE preferences ADD COLUMN palette TEXT NOT NULL DEFAULT 'white'",
      );
    }
  }

  static const _chunkBytes = 256 * 1024;

  Future<PlannerRow> loadPlanner({DatabaseExecutor? executor}) async {
    final db = executor ?? await database;
    // Android's CursorWindow may be smaller than a single planner snapshot.
    // Read one consistent snapshot and reassemble bytes before decoding UTF-8.
    final rows = await db.rawQuery('''
WITH RECURSIVE chunks(pos, size) AS (
  SELECT 1, length(CAST(data AS BLOB)) FROM planner
  UNION ALL
  SELECT pos + $_chunkBytes, size FROM chunks WHERE pos + $_chunkBytes <= size
)
SELECT substr(CAST(data AS BLOB), pos, $_chunkBytes) AS bytes
FROM planner CROSS JOIN chunks ORDER BY pos
''');
    if (rows.isEmpty) return readPlanner(null);
    final bytes = BytesBuilder(copy: false);
    for (final row in rows) {
      bytes.add(row['bytes'] as Uint8List);
    }
    return jsonDecode(utf8.decode(bytes.takeBytes())) as PlannerRow;
  }

  Future<void> savePlanner(Transaction txn, PlannerRow planner) async {
    await txn.insert('planner', {
      'id': 1,
      'data': jsonEncode(planner),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Habit>> loadHabits() async {
    final db = await database;
    final rows = await db.query(
      'habit',
      orderBy: 'sortOrder ASC, createdAt ASC, id ASC',
    );
    return rows.map(_habitFromMap).toList();
  }

  Future<List<HabitEvent>> loadEvents() async {
    final db = await database;
    final rows = await db.query('habit_event', orderBy: 'id ASC');
    return rows.map(_eventFromMap).toList();
  }

  Future<Habit?> loadHabit(int id, {DatabaseExecutor? executor}) async {
    final db = executor ?? await database;
    final rows = await db.query('habit', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : _habitFromMap(rows.first);
  }

  Future<List<HabitEvent>> loadEventsForHabit(
    int id, {
    DatabaseExecutor? executor,
    String? cycleKey,
  }) async {
    final db = executor ?? await database;
    final rows = await db.query(
      'habit_event',
      where: cycleKey == null ? 'habitId = ?' : 'habitId = ? AND cycleKey = ?',
      whereArgs: [id, ?cycleKey],
    );
    return rows.map(_eventFromMap).toList();
  }

  HabitEvent _eventFromMap(Map<String, Object?> row) => HabitEvent(
    id: row['id'] as int,
    habitId: row['habitId'] as int,
    occurredAtEpochMillis: row['occurredAtEpochMillis'] as int,
    cycleKey: row['cycleKey'] as String,
    note: row['note'] as String? ?? '',
    localDate: row['localDate'] as String?,
  );

  Future<List<Reminder>> loadReminders() async {
    final db = await database;
    final rows = await db.query('reminder');
    return rows
        .map(
          (row) => Reminder(
            id: row['id'] as int,
            habitId: row['habitId'] as int,
            minuteOfDay: row['minuteOfDay'] as int,
            enabled: (row['enabled'] as int) == 1,
          ),
        )
        .toList();
  }

  Future<Preferences> loadPreferences() async {
    final db = await database;
    final rows = await db.query(
      'preferences',
      where: 'id = ?',
      whereArgs: const [1],
    );
    if (rows.isEmpty) {
      return const Preferences();
    }
    final row = rows.first;
    return Preferences(
      palette: PandaPalette.fromName(row['palette']),
      themeMode: _enumByName(
        XingzhiThemePreference.values,
        row['themeMode'] as String?,
      ),
      lastQuoteShownDate: row['lastQuoteShownDate'] as String?,
      selectedTab: _enumByName(AppTab.values, row['selectedTab'] as String?),
    );
  }

  Future<int> insertHabit(Habit habit) async {
    final db = await database;
    return db.insert('habit', _habitToMap(habit));
  }

  Future<void> deleteHabit(int habitId) async {
    await inTransaction((txn) => deleteHabitInTx(txn, habitId));
  }

  Future<bool> deleteEvent(int eventId) async {
    final db = await database;
    return await db.delete(
          'habit_event',
          where: 'id = ?',
          whereArgs: [eventId],
        ) ==
        1;
  }

  Future<bool> updateEventNote(int eventId, String note) async {
    final db = await database;
    return await db.update(
          'habit_event',
          {'note': note},
          where: 'id = ?',
          whereArgs: [eventId],
        ) ==
        1;
  }

  Future<void> reorderHabits(List<int> ids) async {
    await inTransaction((txn) async {
      for (var index = 0; index < ids.length; index++) {
        await txn.update(
          'habit',
          {'sortOrder': index},
          where: 'id = ?',
          whereArgs: [ids[index]],
        );
      }
    });
  }

  Future<void> importBackup(
    HabitBackup backup, {
    bool restorePreferences = false,
  }) async {
    await inTransaction((txn) async {
      final row = await txn.rawQuery(
        'SELECT MAX(sortOrder) AS maxOrder FROM habit',
      );
      final offset = (row.first['maxOrder'] as int? ?? -1) + 1;
      final idMap = <int, int>{};
      final ordered = [...backup.habits]
        ..sort((a, b) {
          final order = a.sortOrder.compareTo(b.sortOrder);
          if (order != 0) return order;
          final created = a.createdAt.compareTo(b.createdAt);
          return created != 0 ? created : a.id!.compareTo(b.id!);
        });
      for (var index = 0; index < ordered.length; index++) {
        final habit = ordered[index];
        final values = _habitToMap(habit.copyWith(sortOrder: offset + index))
          ..remove('id');
        final newId = await txn.insert('habit', values);
        idMap[habit.id!] = newId;
        // Pause dates are ASCII. Probe unusually large rows before committing
        // so a device-specific CursorWindow failure rolls back the import.
        if (defaultTargetPlatform == TargetPlatform.android &&
            (values['pausedPeriods'] as String).length > _chunkBytes) {
          await txn.query('habit', where: 'id = ?', whereArgs: [newId]);
        }
      }
      final batch = txn.batch();
      for (final event in backup.events) {
        batch.insert('habit_event', _eventToMap(event, idMap[event.habitId]!));
      }
      for (final reminder in backup.reminders) {
        final values = _reminderToMap(
          reminder.copyWith(habitId: idMap[reminder.habitId]!),
        )..remove('id');
        batch.insert('reminder', values);
      }
      await batch.commit(noResult: true);
      if (backup.planner.isNotEmpty) {
        final planner = await loadPlanner(executor: txn);
        mergePlanner(planner, backup.planner, idMap);
        await savePlanner(txn, planner);
      }
      if (restorePreferences) {
        await txn.update('preferences', {
          'themeMode': backup.preferences.themeMode.name,
          'palette': backup.preferences.palette.name,
          'selectedTab': backup.preferences.selectedTab.name,
        }, where: 'id = 1');
      }
    });
  }

  Future<void> savePreferences(Preferences preferences) async {
    final db = await database;
    await db.insert('preferences', {
      'id': 1,
      ...preferenceData(preferences),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<T> inTransaction<T>(Future<T> Function(Transaction txn) action) async {
    final db = await database;
    return db.transaction(action);
  }

  Future<int> insertHabitInTx(Transaction txn, Habit habit) async {
    return txn.insert('habit', _habitToMap(habit));
  }

  Future<void> updateHabitInTx(Transaction txn, Habit habit) async {
    await txn.update(
      'habit',
      _habitToMap(habit),
      where: 'id = ?',
      whereArgs: [habit.id],
    );
  }

  Future<void> deleteHabitInTx(Transaction txn, int habitId) async {
    await txn.delete('habit', where: 'id = ?', whereArgs: [habitId]);
    final planner = await loadPlanner(executor: txn);
    unlinkPlanner(planner, habitId);
    await savePlanner(txn, planner);
  }

  Future<int> insertEventInTx(Transaction txn, HabitEvent event) =>
      txn.insert('habit_event', _eventToMap(event, event.habitId));

  Map<String, Object?> _eventToMap(HabitEvent event, int habitId) => {
    'habitId': habitId,
    'occurredAtEpochMillis': event.occurredAtEpochMillis,
    'cycleKey': event.cycleKey,
    'note': event.note,
    'localDate': event.localDate ?? dateKeyLocal(eventLocalDate(event)),
  };

  Future<void> updateHabitWarnedCycleInTx(
    Transaction txn,
    int habitId,
    String cycleKey,
  ) async {
    await txn.update(
      'habit',
      {
        'lastWarnedCycleKey': cycleKey,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [habitId],
    );
  }

  Future<int> insertReminderInTx(Transaction txn, Reminder reminder) async {
    return txn.insert('reminder', _reminderToMap(reminder));
  }

  Future<void> deleteRemindersForHabitInTx(Transaction txn, int habitId) async {
    await txn.delete('reminder', where: 'habitId = ?', whereArgs: [habitId]);
  }

  Habit _habitFromMap(Map<String, Object?> row) {
    return Habit(
      id: row['id'] as int,
      name: row['name'] as String,
      type: row['type'] as String == 'goal' ? HabitType.goal : HabitType.quota,
      period: _enumByName(PeriodType.values, row['period'] as String?),
      target: row['target'] as int,
      colorToken: row['colorToken'] as String? ?? 'blue',
      iconId: validIconId(row['iconId']),
      thresholdMode: _enumByName(
        ThresholdMode.values,
        row['thresholdMode'] as String?,
      ),
      fixedThreshold: row['fixedThreshold'] as int?,
      lastWarnedCycleKey: row['lastWarnedCycleKey'] as String?,
      weekdays: (row['weekdays'] as String? ?? '1,2,3,4,5,6,7')
          .split(',')
          .map(int.parse)
          .toList(),
      archivedAt: row['archivedAt'] as int?,
      pausedPeriods: [
        for (final pause
            in jsonDecode(row['pausedPeriods'] as String? ?? '[]') as List)
          HabitPause(pause['start'] as String, pause['end'] as String?),
      ],
      sortOrder: row['sortOrder'] as int? ?? 0,
      createdAt: row['createdAt'] as int,
      updatedAt: row['updatedAt'] as int,
    );
  }

  Map<String, Object?> _habitToMap(Habit habit) {
    return {
      if (habit.id != null) 'id': habit.id,
      'name': habit.name,
      'type': habit.type.name,
      'period': habit.period.name,
      'target': habit.effectiveTarget,
      'colorToken': habit.colorToken,
      'iconId': validIconId(habit.iconId),
      'thresholdMode': habit.thresholdMode.name,
      'fixedThreshold': habit.fixedThreshold,
      'lastWarnedCycleKey': habit.lastWarnedCycleKey,
      'weekdays': habit.weekdays.join(','),
      'archivedAt': habit.archivedAt,
      'pausedPeriods': jsonEncode(habit.pausedPeriods),
      'sortOrder': habit.sortOrder,
      'createdAt': habit.createdAt,
      'updatedAt': habit.updatedAt,
    };
  }

  Map<String, Object?> _reminderToMap(Reminder reminder) {
    return {
      if (reminder.id != null) 'id': reminder.id,
      'habitId': reminder.habitId,
      'minuteOfDay': reminder.minuteOfDay,
      'enabled': reminder.enabled ? 1 : 0,
    };
  }
}

T _enumByName<T extends Enum>(List<T> values, String? name) {
  if (name == null) return values.first;
  for (final value in values) {
    if (value.name == name) return value;
  }
  return values.first;
}
