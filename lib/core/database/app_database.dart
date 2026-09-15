import 'package:sqflite/sqflite.dart';

import '../../domain/models.dart';

class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  static const _version = 1;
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
    await db.execute('''
CREATE TABLE habit (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  type TEXT NOT NULL CHECK(type IN ('goal','quota')),
  period TEXT NOT NULL CHECK(period IN ('daily','weekly','monthly','once')),
  target INTEGER NOT NULL CHECK(target > 0),
  colorToken TEXT NOT NULL DEFAULT 'blue',
  thresholdMode TEXT NOT NULL DEFAULT 'auto' CHECK(thresholdMode IN ('auto','fixed')),
  fixedThreshold INTEGER,
  lastWarnedCycleKey TEXT,
  createdAt INTEGER NOT NULL,
  updatedAt INTEGER NOT NULL
)
''');
    await db.execute('''
CREATE TABLE habit_event (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  habitId INTEGER NOT NULL REFERENCES habit(id) ON DELETE CASCADE,
  occurredAtEpochMillis INTEGER NOT NULL,
  cycleKey TEXT NOT NULL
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
  lastQuoteShownDate TEXT,
  selectedTab TEXT NOT NULL DEFAULT 'home'
)
''');
    await db.insert('preferences', {
      'id': 1,
      'themeMode': 'system',
      'lastQuoteShownDate': null,
      'selectedTab': 'home',
    });
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 1) {
      await _onCreate(db, newVersion);
    }
  }

  Future<List<Habit>> loadHabits() async {
    final db = await database;
    final rows = await db.query('habit', orderBy: 'createdAt ASC, id ASC');
    return rows.map(_habitFromMap).toList();
  }

  Future<List<HabitEvent>> loadEvents() async {
    final db = await database;
    final rows = await db.query('habit_event');
    return rows
        .map(
          (row) => HabitEvent(
            id: row['id'] as int,
            habitId: row['habitId'] as int,
            occurredAtEpochMillis: row['occurredAtEpochMillis'] as int,
            cycleKey: row['cycleKey'] as String,
          ),
        )
        .toList();
  }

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

  Future<List<Reminder>> loadRemindersForHabit(int habitId) async {
    final db = await database;
    final rows = await db.query(
      'reminder',
      where: 'habitId = ?',
      whereArgs: [habitId],
      orderBy: 'minuteOfDay ASC, id ASC',
    );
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

  Future<void> updateHabit(Habit habit) async {
    final db = await database;
    await db.update(
      'habit',
      _habitToMap(habit),
      where: 'id = ?',
      whereArgs: [habit.id],
    );
  }

  Future<void> updateHabitWarnedCycle(int habitId, String cycleKey) async {
    final db = await database;
    await db.update(
      'habit',
      {
        'lastWarnedCycleKey': cycleKey,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [habitId],
    );
  }

  Future<void> deleteHabit(int habitId) async {
    final db = await database;
    await db.delete('habit', where: 'id = ?', whereArgs: [habitId]);
  }

  Future<int> insertEvent(HabitEvent event) async {
    final db = await database;
    return db.insert('habit_event', {
      'habitId': event.habitId,
      'occurredAtEpochMillis': event.occurredAtEpochMillis,
      'cycleKey': event.cycleKey,
    });
  }

  Future<void> deleteEvent(int eventId) async {
    final db = await database;
    await db.delete('habit_event', where: 'id = ?', whereArgs: [eventId]);
  }

  Future<int> insertReminder(Reminder reminder) async {
    final db = await database;
    return db.insert('reminder', _reminderToMap(reminder));
  }

  Future<void> updateReminder(Reminder reminder) async {
    final db = await database;
    await db.update(
      'reminder',
      _reminderToMap(reminder),
      where: 'id = ?',
      whereArgs: [reminder.id],
    );
  }

  Future<void> deleteRemindersForHabit(int habitId) async {
    final db = await database;
    await db.delete('reminder', where: 'habitId = ?', whereArgs: [habitId]);
  }

  Future<void> deleteReminder(int reminderId) async {
    final db = await database;
    await db.delete('reminder', where: 'id = ?', whereArgs: [reminderId]);
  }

  Future<void> savePreferences(Preferences preferences) async {
    final db = await database;
    await db.insert('preferences', {
      'id': 1,
      'themeMode': preferences.themeMode.name,
      'lastQuoteShownDate': preferences.lastQuoteShownDate,
      'selectedTab': preferences.selectedTab.name,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> transaction(
    Future<void> Function(Transaction txn) action,
  ) async {
    final db = await database;
    await db.transaction(action);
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
  }

  Future<int> insertEventInTx(Transaction txn, HabitEvent event) async {
    return txn.insert('habit_event', {
      'habitId': event.habitId,
      'occurredAtEpochMillis': event.occurredAtEpochMillis,
      'cycleKey': event.cycleKey,
    });
  }

  Future<void> deleteEventInTx(Transaction txn, int eventId) async {
    await txn.delete('habit_event', where: 'id = ?', whereArgs: [eventId]);
  }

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

  Future<void> updateReminderInTx(Transaction txn, Reminder reminder) async {
    await txn.update(
      'reminder',
      _reminderToMap(reminder),
      where: 'id = ?',
      whereArgs: [reminder.id],
    );
  }

  Future<void> deleteReminderInTx(Transaction txn, int reminderId) async {
    await txn.delete('reminder', where: 'id = ?', whereArgs: [reminderId]);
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
      thresholdMode: _enumByName(
        ThresholdMode.values,
        row['thresholdMode'] as String?,
      ),
      fixedThreshold: row['fixedThreshold'] as int?,
      lastWarnedCycleKey: row['lastWarnedCycleKey'] as String?,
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
      'thresholdMode': habit.thresholdMode.name,
      'fixedThreshold': habit.fixedThreshold,
      'lastWarnedCycleKey': habit.lastWarnedCycleKey,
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
