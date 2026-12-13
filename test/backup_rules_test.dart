import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:xingzhi/domain/backup_rules.dart';
import 'package:xingzhi/domain/icon_catalog.dart';
import 'package:xingzhi/domain/models.dart';

void main() {
  final day = DateTime(2026, 10, 12).millisecondsSinceEpoch;
  final habit = Habit(
    id: 7,
    name: '阅读,"每日"',
    type: HabitType.goal,
    period: PeriodType.daily,
    target: 2,
    weekdays: const [1, 3, 5],
    sortOrder: 4,
    createdAt: day,
    updatedAt: day,
  );
  final event = HabitEvent(
    id: 3,
    habitId: 7,
    occurredAtEpochMillis: day,
    cycleKey: '2026-10-12',
    localDate: '2026-10-12',
    note: '=HYPERLINK("https://example.com")\n感受',
  );
  final backup = HabitBackup(
    habits: [habit],
    events: [event],
    reminders: const [Reminder(id: 9, habitId: 7, minuteOfDay: 540)],
    preferences: const Preferences(themeMode: XingzhiThemePreference.dark),
    exportedAt: day,
  );

  test('完整JSON备份可往返，保留颜色、日期、备注、星期与提醒', () {
    final restored = decodeBackup(encodeBackup(backup));
    expect(restored.habits.single.weekdays, [1, 3, 5]);
    expect(restored.habits.single.sortOrder, 4);
    expect(restored.events.single.note, event.note);
    expect(restored.events.single.localDate, '2026-10-12');
    expect(restored.reminders.single.minuteOfDay, 540);
    expect(restored.preferences.themeMode, XingzhiThemePreference.dark);
  });

  for (final (table, limit) in [
    ('habits', 10000),
    ('events', 100000),
    ('reminders', 50000),
  ]) {
    test('属性：追加后 $table 达到 v1 条数上限仍合法，多一条则拒绝导入和导出', () {
      // Distinct IDs and (habit, minute) pairs keep all other checks valid.
      HabitBackup many(int count) => HabitBackup(
        habits: switch (table) {
          'habits' => List.generate(count, (i) => habit.copyWith(id: i + 1)),
          'reminders' => List.generate(
            (count + 1439) ~/ 1440,
            (i) => habit.copyWith(id: i + 1),
          ),
          _ => backup.habits,
        },
        events: [
          if (table == 'events')
            for (var i = 1; i <= count; i++) event.copyWith(id: i, note: ''),
        ],
        reminders: [
          if (table == 'reminders')
            for (var i = 0; i < count; i++)
              Reminder(
                id: i + 1,
                habitId: i ~/ 1440 + 1,
                minuteOfDay: i % 1440,
              ),
        ],
        preferences: backup.preferences,
        exportedAt: day,
      );
      final atLimit = many(limit);
      final text = encodeBackup(atLimit);
      // 100k event rows exceed the separate 10 MiB file budget.
      final restored = table == 'events'
          ? validateBackup(atLimit)
          : decodeBackup(text);
      expect(switch (table) {
        'habits' => restored.habits.length,
        'events' => restored.events.length,
        _ => restored.reminders.length,
      }, limit);
      final overLimit = many(limit + 1);
      expect(() => encodeBackup(overLimit), throwsFormatException);
      if (table == 'events') {
        expect(() => validateBackup(overLimit), throwsFormatException);
      } else {
        final raw = jsonEncode(backupData(overLimit));
        expect(utf8.encode(raw).length, lessThan(maximumBackupBytes));
        expect(() => decodeBackup(raw), throwsFormatException);
      }
    });
  }

  test('所有配色可在 v1 备份往返，缺失或无法识别时仅配色回退纯白', () {
    final data = backupData(backup);
    final prefs = data['preferences'] as Map<String, dynamic>;
    void check(PandaPalette expected) {
      final snapshot = decodeBackup(jsonEncode(data));
      expect(snapshot.preferences.palette, expected);
      expect(snapshot.preferences.themeMode, XingzhiThemePreference.dark);
      expect(
        decodeBackup(encodeBackup(snapshot)).preferences.palette,
        expected,
      );
    }

    prefs.remove('palette');
    check(PandaPalette.white);
    for (final palette in PandaPalette.values) {
      prefs['palette'] = palette.name;
      check(palette);
    }
    for (final value in [null, false, 4, {}, [], '', 'future']) {
      prefs['palette'] = value;
      check(PandaPalette.white);
    }
  });

  test('习惯和倒数日图标随 v1 备份往返，旧版、未知和无效图标回退到自动', () {
    final json = jsonDecode(encodeBackup(backup));
    final row = json['habits'].single as Map;
    expect(row.containsKey('iconId'), isFalse);
    final date = <String, dynamic>{
      'id': 'exam',
      'date': '2028-01-01',
      'title': '考试',
      'remind': false,
      'pinned': true,
    };
    json['planner'] = {
      'dates': [date],
    };
    void check(String? expected) {
      final snapshot = decodeBackup(jsonEncode(json));
      expect(snapshot.habits.single.iconId, expected);
      expect(snapshot.planner['dates'].single['iconId'], expected);
      expect(
        decodeBackup(encodeBackup(snapshot)).habits.single.iconId,
        expected,
      );
    }

    check(null);
    for (final id in habitIcons.keys) {
      row['iconId'] = date['iconId'] = id;
      check(id);
    }
    for (final id in [null, 42, [], {}, '', '../panda', 'missing-icon']) {
      row['iconId'] = date['iconId'] = id;
      check(null);
    }
  });

  test('版本、外键、重复ID或空星期有错时拒绝导入', () {
    final original = jsonDecode(encodeBackup(backup)) as Map<String, dynamic>;
    expect(() => decodeBackup('{"version": 999}'), throwsFormatException);
    final duplicate = jsonDecode(encodeBackup(backup)) as Map<String, dynamic>;
    (duplicate['habits'] as List).add((duplicate['habits'] as List).first);
    expect(() => decodeBackup(jsonEncode(duplicate)), throwsFormatException);
    (original['events'] as List).first['habitId'] = 99;
    expect(() => decodeBackup(jsonEncode(original)), throwsFormatException);
    final invalid = jsonDecode(encodeBackup(backup)) as Map<String, dynamic>;
    (invalid['habits'] as List).first['weekdays'] = [];
    expect(() => decodeBackup(jsonEncode(invalid)), throwsFormatException);
  });

  test('CSV转义引号换行并阻止名称和备注作为表格公式执行', () {
    final csv = exportEventsCsv([habit.copyWith(name: ' +SUM(1,2)')], [event]);
    expect(csv.startsWith('\uFEFF'), isTrue);
    expect(csv, contains('"\' +SUM(1,2)"'));
    expect(csv, contains('"\'=HYPERLINK(""https://example.com"")\n感受"'));
    expect(csv, contains('2026-10-12'));
  });

  test('非法日历日期和提醒分钟不能进入备份', () {
    final invalid = jsonDecode(encodeBackup(backup)) as Map<String, dynamic>;
    (invalid['events'] as List).first['localDate'] = '2026-02-31';
    expect(() => decodeBackup(jsonEncode(invalid)), throwsFormatException);
    final minutes = jsonDecode(encodeBackup(backup)) as Map<String, dynamic>;
    (minutes['reminders'] as List).first['minuteOfDay'] = 1440;
    expect(() => decodeBackup(jsonEncode(minutes)), throwsFormatException);
  });

  test('记录日期必须落在保存的周期内，不受习惯后来修改周期影响', () {
    final invalid = jsonDecode(encodeBackup(backup)) as Map<String, dynamic>;
    (invalid['events'] as List).first['localDate'] = '2026-10-13';
    expect(() => decodeBackup(jsonEncode(invalid)), throwsFormatException);
    final changed = HabitBackup(
      habits: [habit.copyWith(period: PeriodType.weekly)],
      events: backup.events,
      reminders: backup.reminders,
      preferences: backup.preferences,
      exportedAt: day,
    );
    expect(
      decodeBackup(encodeBackup(changed)).events.single.cycleKey,
      '2026-10-12',
    );
  });

  test('可接受的大备份不会因二次排版膨胀而无法恢复', () {
    final big = HabitBackup(
      habits: backup.habits,
      events: [
        for (var id = 1; id <= 65000; id++) event.copyWith(id: id, note: ''),
      ],
      reminders: backup.reminders,
      preferences: backup.preferences,
      exportedAt: backup.exportedAt,
    );
    final compact = encodeBackup(big);
    final pretty = const JsonEncoder.withIndent('  ')
        .convert(jsonDecode(compact));
    expect(utf8.encode(compact).length, lessThan(maximumBackupBytes));
    expect(utf8.encode(pretty).length, greaterThan(maximumBackupBytes));
    final validated = validateBackup(decodeBackup(compact));
    expect(validated.events.length, 65000);
  });
}
