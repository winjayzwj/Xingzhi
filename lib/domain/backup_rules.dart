import 'dart:convert';

import 'cycle.dart';
import 'habit_rules.dart';
import 'icon_catalog.dart';
import 'models.dart';

part 'planner.dart';

const maximumBackupBytes = 10 * 1024 * 1024;
const _maxHabits = 10000, _maxEvents = 100000, _maxReminders = 50000;

class HabitBackup {
  const HabitBackup({
    required this.habits,
    required this.events,
    required this.reminders,
    required this.preferences,
    required this.exportedAt,
    this.planner = const {},
  });

  final List<Habit> habits;
  final List<HabitEvent> events;
  final List<Reminder> reminders;
  final Preferences preferences;
  final int exportedAt;
  final Map<String, dynamic> planner;
}

String encodeBackup(HabitBackup backup) {
  // Appending two valid files can exceed the v1 reader's per-list limits.
  if (backup.habits.length > _maxHabits ||
      backup.events.length > _maxEvents ||
      backup.reminders.length > _maxReminders) {
    throw const FormatException('数据超过备份上限，未导出。最多支持 1 万个习惯、10 万条记录和 5 万个提醒。');
  }
  return jsonEncode(backupData(backup));
}

Map<String, dynamic> backupData(HabitBackup backup) => {
  'format': 'xingzhi',
  'version': 1,
  'exportedAt': backup.exportedAt,
  if (backup.planner.isNotEmpty) 'planner': {...backup.planner, 'timer': null},
  'habits': [
    for (final habit in backup.habits)
      {
        'id': habit.id,
        'name': habit.name,
        'type': habit.type.name,
        'period': habit.period.name,
        'target': habit.target,
        'colorToken': habit.colorToken,
        'iconId': ?validIconId(habit.iconId),
        'thresholdMode': habit.thresholdMode.name,
        'fixedThreshold': habit.fixedThreshold,
        'lastWarnedCycleKey': habit.lastWarnedCycleKey,
        'weekdays': habit.weekdays,
        'archivedAt': habit.archivedAt,
        if (habit.pausedPeriods.isNotEmpty)
          'pausedPeriods': [
            for (final pause in habit.pausedPeriods) pause.toJson(),
          ],
        'sortOrder': habit.sortOrder,
        'createdAt': habit.createdAt,
        'updatedAt': habit.updatedAt,
      },
  ],
  'events': [
    for (final event in backup.events)
      {
        'id': event.id,
        'habitId': event.habitId,
        'occurredAtEpochMillis': event.occurredAtEpochMillis,
        'cycleKey': event.cycleKey,
        'localDate': event.localDate ?? dateKeyLocal(eventLocalDate(event)),
        'note': event.note,
      },
  ],
  'reminders': [
    for (final reminder in backup.reminders)
      {
        'id': reminder.id,
        'habitId': reminder.habitId,
        'minuteOfDay': reminder.minuteOfDay,
        'enabled': reminder.enabled,
      },
  ],
  'preferences': preferenceData(backup.preferences),
};

Map<String, dynamic> preferenceData(Preferences preferences) => {
  'themeMode': preferences.themeMode.name,
  'palette': preferences.palette.name,
  'selectedTab': preferences.selectedTab.name,
  'lastQuoteShownDate': preferences.lastQuoteShownDate,
};

HabitBackup decodeBackup(String content) {
  if (utf8.encode(content).length > maximumBackupBytes) {
    throw const FormatException('备份文件不能超过 10 MB');
  }
  final json = _object(
    jsonDecode(content.replaceFirst(RegExp(r'^\uFEFF'), '')),
  );
  return _decodeBackupObject(json);
}

/// Internal snapshots are validated without imposing the file budget again.
HabitBackup validateBackup(HabitBackup backup) =>
    _decodeBackupObject(backupData(backup));

HabitBackup _decodeBackupObject(Map<String, dynamic> json) {
  if (json['format'] != 'xingzhi' || json['version'] != 1) {
    throw const FormatException('备份格式或版本不受支持，仅支持第 1 版 JSON 备份。');
  }
  final exportedAt = _timestamp(json['exportedAt']);
  final habitIds = <int>{};
  final habits = <Habit>[];
  for (final row in _rows(json['habits'], _maxHabits)) {
    final id = _id(row['id']);
    if (!habitIds.add(id)) throw const FormatException('习惯 ID 重复');
    final rawDays = row['weekdays'];
    if (rawDays is! List || rawDays.isEmpty || rawDays.length > 7) {
      throw const FormatException('星期计划无效');
    }
    final weekdays = rawDays.map((value) => _integer(value, 1, 7)).toList();
    final color = _string(row['colorToken'], 30);
    if (!const [
      'blue',
      'gold',
      'coral',
      'cyan',
      'sage',
      'sky',
      'wheat',
      'mist',
      'teal',
      'sun',
      'orange',
      'ice',
    ].contains(color)) {
      throw const FormatException('标识色无效');
    }
    final warned = row['lastWarnedCycleKey'];
    if (warned != null) _cycleKey(warned);
    final pauses = <HabitPause>[];
    for (final pause in _rows(row['pausedPeriods'] ?? [], 100000)) {
      final start = _date(pause['start']);
      final end = pause['end'] == null ? null : _date(pause['end']);
      if ((end != null && start.compareTo(end) >= 0) ||
          (pauses.isNotEmpty && pauses.last.end == null) ||
          (end == null && row['archivedAt'] == null)) {
        throw const FormatException('归档日期范围无效');
      }
      pauses.add(HabitPause(start, end));
    }
    final habit = Habit(
      id: id,
      name: _string(row['name'], 40, nonEmpty: true),
      type: _enum(HabitType.values, row['type']),
      period: _enum(PeriodType.values, row['period']),
      target: _integer(row['target'], 1, 999),
      colorToken: color,
      iconId: validIconId(row['iconId']),
      thresholdMode: _enum(ThresholdMode.values, row['thresholdMode']),
      fixedThreshold: row['fixedThreshold'] == null
          ? null
          : _integer(row['fixedThreshold'], 1, 999),
      lastWarnedCycleKey: warned as String?,
      weekdays: weekdays,
      archivedAt: row['archivedAt'] == null
          ? null
          : _timestamp(row['archivedAt']),
      pausedPeriods: pauses,
      sortOrder: _integer(row['sortOrder'], 0, 2147483647),
      createdAt: _timestamp(row['createdAt']),
      updatedAt: _timestamp(row['updatedAt']),
    );
    try {
      validateHabit(habit);
    } on ArgumentError catch (error) {
      throw FormatException(error.message.toString());
    }
    if (habit.updatedAt < habit.createdAt ||
        (habit.archivedAt != null && habit.archivedAt! < habit.createdAt)) {
      throw const FormatException('习惯时间范围无效');
    }
    habits.add(habit);
  }
  final eventIds = <int>{};
  final events = <HabitEvent>[];
  for (final row in _rows(json['events'], _maxEvents)) {
    final id = _id(row['id']);
    if (!eventIds.add(id)) throw const FormatException('记录 ID 重复');
    final habitId = _id(row['habitId']);
    if (!habitIds.contains(habitId)) throw const FormatException('记录关联的习惯不存在');
    final key = _cycleKey(row['cycleKey']);
    final localDate = _date(row['localDate']);
    final period = key == 'once'
        ? PeriodType.once
        : key.contains('-W')
        ? PeriodType.weekly
        : key.length == 7
        ? PeriodType.monthly
        : PeriodType.daily;
    if (period != PeriodType.once &&
        cycleKeyFor(period, DateTime.parse(localDate)) != key) {
      throw const FormatException('记录日期与保存的周期不一致');
    }
    events.add(
      HabitEvent(
        id: id,
        habitId: habitId,
        occurredAtEpochMillis: _timestamp(row['occurredAtEpochMillis']),
        cycleKey: key,
        localDate: localDate,
        note: _string(row['note'], 500),
      ),
    );
  }
  final reminderIds = <int>{};
  final reminderTimes = <String>{};
  final reminders = <Reminder>[];
  for (final row in _rows(json['reminders'], _maxReminders)) {
    final id = _id(row['id']);
    final habitId = _id(row['habitId']);
    final minute = _integer(row['minuteOfDay'], 0, 1439);
    if (!reminderIds.add(id) || !reminderTimes.add('$habitId:$minute')) {
      throw const FormatException('提醒 ID 或时间重复');
    }
    if (!habitIds.contains(habitId)) throw const FormatException('提醒关联的习惯不存在');
    if (row['enabled'] is! bool) throw const FormatException('提醒开关无效');
    reminders.add(
      Reminder(
        id: id,
        habitId: habitId,
        minuteOfDay: minute,
        enabled: row['enabled'] as bool,
      ),
    );
  }
  final prefs = _object(json['preferences']);
  return HabitBackup(
    habits: habits,
    events: events,
    reminders: reminders,
    exportedAt: exportedAt,
    planner: readPlanner(json['planner'], habitIds: habitIds),
    preferences: Preferences(
      themeMode: _enum(XingzhiThemePreference.values, prefs['themeMode']),
      palette: PandaPalette.fromName(prefs['palette']),
      selectedTab: _enum(AppTab.values, prefs['selectedTab']),
      lastQuoteShownDate: prefs['lastQuoteShownDate'] == null
          ? null
          : _date(prefs['lastQuoteShownDate']),
    ),
  );
}

String exportEventsCsv(List<Habit> habits, List<HabitEvent> events) {
  final byId = {for (final habit in habits) habit.id: habit};
  final sorted = [
    ...events,
  ]..sort((a, b) => a.occurredAtEpochMillis.compareTo(b.occurredAtEpochMillis));
  final rows = <List<Object?>>[
    [
      'record_id',
      'habit_id',
      'habit_name',
      'type',
      'period',
      'target',
      'local_date',
      'occurred_at_utc',
      'cycle_key',
      'note',
    ],
    for (final event in sorted)
      if (byId.containsKey(event.habitId))
        [
          event.id,
          event.habitId,
          byId[event.habitId]!.name,
          byId[event.habitId]!.type.name,
          byId[event.habitId]!.period.name,
          byId[event.habitId]!.target,
          dateKeyLocal(eventLocalDate(event)),
          DateTime.fromMillisecondsSinceEpoch(
            event.occurredAtEpochMillis,
            isUtc: true,
          ).toIso8601String(),
          event.cycleKey,
          event.note,
        ],
  ];
  return '\uFEFF${rows.map((row) => row.map(_csvCell).join(',')).join('\r\n')}\r\n';
}

String _csvCell(Object? value) {
  var text = value?.toString() ?? '';
  if (value is String &&
      (RegExp(r'^\s*[=+\-@]').hasMatch(text) ||
          text.startsWith('\t') ||
          text.startsWith('\r'))) {
    text = "'$text";
  }
  return '"${text.replaceAll('"', '""')}"';
}

Map<String, dynamic> _object(Object? value) {
  if (value is! Map<String, dynamic>) throw const FormatException('备份对象结构无效');
  return value;
}

Iterable<Map<String, dynamic>> _rows(Object? value, int maximum) {
  if (value is! List || value.length > maximum) {
    throw const FormatException('备份列表无效或条目过多');
  }
  return value.map(_object);
}

int _integer(Object? value, int minimum, int maximum) {
  if (value is! int || value < minimum || value > maximum) {
    throw const FormatException('备份数值无效');
  }
  return value;
}

int _id(Object? value) => _integer(value, 1, 2147483647);
int _timestamp(Object? value) =>
    _integer(value, 0, DateTime(2101).millisecondsSinceEpoch);

String _string(Object? value, int maximum, {bool nonEmpty = false}) {
  if (value is! String ||
      value.length > maximum ||
      (nonEmpty && value.trim().isEmpty)) {
    throw const FormatException('备份文本无效或过长');
  }
  return value;
}

T _enum<T extends Enum>(List<T> values, Object? name) {
  for (final value in values) {
    if (value.name == name) return value;
  }
  throw const FormatException('备份枚举字段无效');
}

String _date(Object? value) {
  if (value is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
    throw const FormatException('备份日期无效');
  }
  final date = DateTime.tryParse(value);
  if (date == null ||
      date.year < 1900 ||
      date.year > 2100 ||
      dateKeyLocal(date) != value) {
    throw const FormatException('备份日期无效');
  }
  return value;
}

String _cycleKey(Object? value) {
  if (value == 'once') return 'once';
  if (value is! String) throw const FormatException('备份周期无效');
  if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return _date(value);
  if (RegExp(r'^\d{4}-\d{2}$').hasMatch(value)) {
    _date('$value-01');
    return value;
  }
  if (RegExp(r'^\d{4}-W\d{2}$').hasMatch(value)) {
    final date = cycleStartDate(PeriodType.weekly, value);
    if (date.year >= 1900 &&
        date.year <= 2100 &&
        cycleKeyFor(PeriodType.weekly, date) == value) {
      return value;
    }
  }
  throw const FormatException('备份周期无效');
}
