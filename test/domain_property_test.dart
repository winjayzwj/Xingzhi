import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:xingzhi/domain/backup_rules.dart';
import 'package:xingzhi/domain/cycle.dart';
import 'package:xingzhi/domain/habit_rules.dart';
import 'package:xingzhi/domain/models.dart';
import 'package:xingzhi/domain/review_rules.dart';
import 'package:xingzhi/domain/stats_rules.dart';

const _habit = Habit(
  id: 1,
  name: '习惯',
  type: HabitType.goal,
  period: PeriodType.daily,
  target: 1,
  createdAt: 0,
  updatedAt: 0,
);

String _backup(Habit habit, List<HabitEvent> events) => encodeBackup(
  HabitBackup(
    habits: [habit],
    events: events,
    reminders: const [Reminder(id: 1, habitId: 1, minuteOfDay: 0)],
    preferences: const Preferences(),
    exportedAt: 1,
  ),
);

void main() {
  test('全部合法目标上的自动阈值和预警跨越，超额记录不再提醒', () {
    const item = HabitEvent(
      habitId: 1,
      cycleKey: 'once',
      occurredAtEpochMillis: 0,
    );
    for (var t = 1; t <= 999; t++) {
      final quota = _habit.copyWith(
        type: HabitType.quota,
        period: PeriodType.once,
        target: t,
      );
      final threshold = (t + 4) ~/ 5;
      expect(automaticThreshold(t), threshold);
      final fixed = quota.copyWith(thresholdMode: ThresholdMode.fixed);
      for (final value in {0, 1, t, t + 1}) {
        final valid = value >= 1 && value <= t;
        expect(
          () => validateHabit(fixed.copyWith(fixedThreshold: value)),
          valid ? returnsNormally : throwsArgumentError,
        );
      }
      for (final n in {
        0,
        t - threshold - 1,
        t - threshold,
        t + 1,
      }.where((n) => n >= 0)) {
        final rows = List.filled(n, item);
        bool warns(Habit h) =>
            shouldWarnOnRecord(habit: h, events: rows, cycleKey: 'once');
        expect(warns(quota), n + 1 == t - threshold);
        expect(warns(quota.copyWith(lastWarnedCycleKey: 'once')), isFalse);
        expect(
          allowsRecord(currentStateFor(quota, rows, DateTime(2026))),
          isTrue,
        );
        final goal = quota.copyWith(type: HabitType.goal);
        expect(
          allowsRecord(currentStateFor(goal, rows, DateTime(2026))),
          n < t,
        );
      }
    }
  });

  test('日、周、月边界可逆，跨时区旧事件保留原始周期', () {
    for (var year = 1900; year <= 2100; year++) {
      for (final month in [1, 3, 11]) {
        for (final offset in [-3, 0, 1, 4, 7, 11]) {
          final day = DateTime(year, month, offset);
          for (final period in PeriodType.values.where(
            (p) => p != PeriodType.once,
          )) {
            final key = cycleKeyFor(period, day);
            final first = cycleStartDate(period, key);
            final last = cycleEndDate(period, key);
            expect(
              !day.isBefore(first) && !day.isAfter(last),
              isTrue,
              reason: '$day $key',
            );
            if (period == PeriodType.weekly) {
              expect((first.weekday, last.weekday), (1, 7));
            }
            for (final delta in [-40, 40]) {
              final event = HabitEvent(
                habitId: 1,
                cycleKey: key,
                occurredAtEpochMillis: DateTime(
                  year,
                  month,
                  offset + delta,
                ).millisecondsSinceEpoch,
              );
              expect(eventLocalDate(event), delta < 0 ? first : last);
              expect(
                eventLocalDate(event.copyWith(localDate: dateKeyLocal(day))),
                day,
              );
            }
          }
        }
      }
    }
  });

  test('逐日状态机与备份还原后的计划、统计、连续和周对比一致', () {
    final random = Random(202612);
    for (var trial = 0; trial < 128; trial++) {
      DateTime day(int i) =>
          DateTime(2020 + trial % 7, [1, 3, 11][trial % 3], i - 28);
      final end = 36 + random.nextInt(28);
      final target = 1 + random.nextInt(5);
      final weekdays = (List.generate(
        7,
        (i) => i + 1,
      )..shuffle(random)).take(1 + random.nextInt(7)).toList();
      final goal = trial.isEven;
      final created = day(0).millisecondsSinceEpoch;
      var h = _habit.copyWith(
        type: goal ? HabitType.goal : HabitType.quota,
        target: target,
        weekdays: weekdays,
        createdAt: created,
        updatedAt: created,
      );
      final events = <HabitEvent>[];
      final active = <int>{}, met = <int>{};
      var current = 0, longest = 0;
      for (var i = 0; i <= end; i++) {
        final paused = i < end && random.nextInt(4) == 0;
        if (random.nextBool()) h = changeArchiveStatus(h, true, day(i));
        h = changeArchiveStatus(h, paused, day(i));
        if (paused || !weekdays.contains(day(i).weekday)) continue;
        active.add(i);
        final count = random.nextInt(target + 2);
        for (var j = 0; j < count; j++) {
          events.add(
            HabitEvent(
              id: events.length + 1,
              habitId: 1,
              cycleKey: dateKeyLocal(day(i)),
              occurredAtEpochMillis: day(end).millisecondsSinceEpoch,
              localDate: dateKeyLocal(day(i)),
            ),
          );
        }
        final success = goal ? count >= target : count <= target;
        if (success) met.add(i);
        if (i < end || (goal && success)) {
          current = success ? current + 1 : 0;
          longest = max(longest, current);
        }
      }
      final data = decodeBackup(_backup(h, events..shuffle(random)));
      final habit = data.habits.single;
      for (var i = -1; i <= end + 1; i++) {
        final allowed = active.contains(i);
        expect(
          () => validateRecordDay(habit, day(i), day(end)),
          allowed ? returnsNormally : throwsArgumentError,
          reason: 'trial $trial day $i',
        );
      }
      final from = random.nextInt(end + 1);
      final stats = computeStats(
        habits: data.habits,
        events: data.events,
        localNow: day(end),
        startDate: day(from),
      );
      final summary = stats.summaries.single;
      int closed(Set<int> dates) =>
          dates.where((i) => i >= from && i < end).length;
      final total = closed(active), done = closed(met);
      expect((summary.endedCycleCount, summary.metCycleCount), (total, done));
      expect(
        goal ? stats.goalRatePercent : stats.quotaRatePercent,
        total == 0 ? null : (100 * done / total).round(),
      );
      expect(
        (summary.streak.current, summary.streak.longest),
        (current, longest),
      );
      expect(
        currentGoalStreak(
          habits: data.habits,
          events: data.events,
          localNow: day(end),
        ),
        goal ? current : 0,
      );
      final trend = dailyRecordTrend(
        data.events,
        day(end),
        startDate: day(from),
      );
      expect(stats.totalRecords, trend.reduce((a, b) => a + b));
      final pairs = active.where(
        (i) =>
            goal &&
            i > end - day(end).weekday &&
            i < end &&
            active.contains(i - 7),
      );
      final review = weeklyGoalReview(
        habits: data.habits,
        events: data.events,
        localNow: day(end),
      );
      expect(
        (
          review.scheduledCount,
          review.completedCount,
          review.previousCompletedCount,
        ),
        (
          pairs.length,
          pairs.where(met.contains).length,
          pairs.where((i) => met.contains(i - 7)).length,
        ),
      );
    }
  });

  test('已结束周期按末日入窗，跨暂停整段排除，创建残缺周期和今天不结算', () {
    final random = Random(421);
    for (var trial = 0; trial < 96; trial++) {
      DateTime day(int i) => DateTime(2024, 1, i);
      final begin = random.nextInt(50),
          from = random.nextInt(110),
          pause = 60 + random.nextInt(30);
      for (final period in [PeriodType.weekly, PeriodType.monthly]) {
        final h = _habit.copyWith(
          period: period,
          createdAt: day(begin).millisecondsSinceEpoch,
        );
        final resumed = changeArchiveStatus(
          changeArchiveStatus(h, true, day(pause)),
          false,
          day(pause + 1),
        );
        var expected = 0;
        for (var i = from; i < 160; i++) {
          final date = day(i), weekly = period == PeriodType.weekly;
          if (weekly ? date.weekday != 7 : day(i + 1).day != 1) continue;
          final start = i - (weekly ? 6 : date.day - 1);
          if (start >= begin && (pause < start || pause > i)) expected++;
        }
        expect(
          computeStats(
            habits: [resumed],
            events: [],
            localNow: day(160),
            startDate: day(from),
            endDate: day(200),
          ).goalEndedCycles,
          expected,
        );
      }
    }
  });

  test('乱序历史按习惯和周期隔离，撤销与时间、ID 双键排序一致', () {
    final random = Random(1213);
    for (final period in PeriodType.values) {
      for (var n = 0; n <= 96; n++) {
        final key = cycleKeyFor(period, DateTime(2026, 12, 1));
        final rows = List.generate(
          n,
          (i) => HabitEvent(
            id: i == 0 ? null : i,
            habitId: 1 + random.nextInt(3),
            cycleKey: random.nextBool() ? key : 'other',
            occurredAtEpochMillis: random.nextInt(8),
          ),
        )..shuffle(random);
        final expected =
            rows.where((e) => e.habitId == 1 && e.cycleKey == key).toList()
              ..sort((a, b) {
                final time = b.occurredAtEpochMillis.compareTo(
                  a.occurredAtEpochMillis,
                );
                return time != 0 ? time : (b.id ?? 0).compareTo(a.id ?? 0);
              });
        expect(latestEventForCycle(rows, 1, key), same(expected.firstOrNull));
      }
    }
  });

  test('一次性完成属于达标日，撤销在相同写入时间按 ID 排序', () {
    final random = Random(888);
    final now = DateTime(2025, 3, 28);
    final events = List.generate(
      28,
      (i) => HabitEvent(
        id: i + 1,
        habitId: 1,
        cycleKey: 'once',
        occurredAtEpochMillis: now.millisecondsSinceEpoch,
        localDate: dateKeyLocal(DateTime(2025, 3, i + 1)),
      ),
    );
    for (var target = 1; target <= 28; target++) {
      final h = _habit.copyWith(
        target: target,
        period: PeriodType.once,
        createdAt: DateTime(2025, 3).millisecondsSinceEpoch,
      );
      events.shuffle(random);
      expect(
        latestEventForCycle(
          [...events, events.first.copyWith(id: 99, habitId: 2)],
          1,
          'once',
        )?.id,
        28,
      );
      for (final shift in [-1, 0, 1]) {
        final day = DateTime(2025, 3, target + shift);
        final stats = computeStats(
          habits: [h],
          events: events,
          localNow: now,
          startDate: day,
          endDate: day,
        );
        expect(stats.oneTimeGoalCompletedCount, shift == 0 ? 1 : 0);
        expect(stats.goalRatePercent, isNull);
      }
    }
  });

  test('备份拒绝语义损坏，CSV 对含引号和空白的公式前缀转义', () {
    const event = HabitEvent(
      id: 1,
      habitId: 1,
      cycleKey: '2024-02-29',
      occurredAtEpochMillis: 0,
      localDate: '2024-02-29',
    );
    final raw = _backup(_habit, [event]);
    for (final (table, key, invalid) in <(String, String, List<Object>)>[
      ('habits', 'target', [0, -1, 1000, 1.1]),
      (
        'habits',
        'weekdays',
        [
          [],
          [0],
          [8],
          [1, 1],
        ],
      ),
      (
        'habits',
        'pausedPeriods',
        [
          for (final end in [null, '2024-02-29', '2024-02-28'])
            [
              {'start': '2024-02-29', 'end': end},
            ],
        ],
      ),
      ('events', 'habitId', [0, 2]),
      ('events', 'localDate', ['2023-02-29', '2024-03-01']),
      ('events', 'cycleKey', ['2024-W99', '2024-13']),
      ('reminders', 'minuteOfDay', [-1, 1440]),
      ('reminders', 'enabled', [1, 'false']),
    ]) {
      for (final value in invalid) {
        final json = jsonDecode(raw);
        json[table][0][key] = value;
        expect(
          () => decodeBackup(jsonEncode(json)),
          throwsFormatException,
          reason: '$table.$key = $value',
        );
      }
    }
    for (final table in ['habits', 'events', 'reminders']) {
      final json = jsonDecode(raw);
      json[table].add(json[table][0]);
      expect(() => decodeBackup(jsonEncode(json)), throwsFormatException);
    }
    for (final prefix in ['', ' ', '\t', '\r\n']) {
      for (final op in ['=', '+', '-', '@']) {
        final text = '$prefix$op"1,2"';
        final csv = exportEventsCsv(
          [_habit.copyWith(name: text)],
          [event.copyWith(note: text)],
        );
        expect(csv, startsWith('\uFEFF'));
        expect('"\'$prefix$op""1,2"""'.allMatches(csv).length, 2);
      }
    }
  });
}
