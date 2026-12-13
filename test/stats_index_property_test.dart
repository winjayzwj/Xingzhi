import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:xingzhi/domain/cycle.dart';
import 'package:xingzhi/domain/habit_rules.dart';
import 'package:xingzhi/domain/models.dart';
import 'package:xingzhi/domain/stats_rules.dart';

void main() {
  test('按任意顺序切换统计时段，结果等于逐日结算', () {
    final random = Random(1209);
    DateTime day(int n) => DateTime(2023, 12, 20 + n);
    for (var trial = 0; trial < 64; trial++) {
      final created = random.nextInt(40);
      final end = 60 + random.nextInt(65);
      final habit = Habit(
        id: 1,
        name: '习惯',
        period: PeriodType.values[trial % 4],
        type: HabitType.values[trial ~/ 4 % 2],
        target: random.nextInt(3) + 1,
        createdAt: day(created).millisecondsSinceEpoch,
        updatedAt: day(created).millisecondsSinceEpoch,
        weekdays: [1, 3, 5, 6],
        archivedAt: trial % 3 == 0 ? day(89).millisecondsSinceEpoch : null,
        pausedPeriods: [
          HabitPause(dateKeyLocal(day(51)), dateKeyLocal(day(58))),
        ],
      );
      final records = <HabitEvent>[];
      for (var n = 0; n < 128; n++) {
        final count = random.nextInt(4);
        for (var i = 0; i < count; i++) {
          records.add(
            HabitEvent(
              habitId: 1,
              occurredAtEpochMillis: day(n).millisecondsSinceEpoch,
              cycleKey: cycleKeyFor(habit.period, day(n)),
              localDate: i.isOdd ? null : dateKeyLocal(day(n)),
            ),
          );
        }
      }
      if (trial % 3 != 0) records.shuffle(random);
      final index = StatsIndex(
        habits: [habit],
        events: records,
        localNow: day(end),
      );
      final valid = records.where((event) {
        final when = eventLocalDate(event);
        return !when.isBefore(day(created)) &&
            !when.isAfter(day(end)) &&
            (!habit.isArchived || !when.isAfter(day(89)));
      }).toList();
      final daily = <DateTime, int>{};
      for (final event in records) {
        final when = eventLocalDate(event);
        daily[when] = (daily[when] ?? 0) + 1;
      }
      valid.sort((a, b) => eventLocalDate(a).compareTo(eventLocalDate(b)));
      for (final width in [30, 7, 90, 30]) {
        final from = day(end - width + 1);
        final to = day(end - 1);
        final stats = index.window(startDate: from, endDate: to);
        final summary = stats.summaries.single;
        expect(
          summary.recordCount,
          valid
              .where(
                (e) =>
                    !eventLocalDate(e).isBefore(from) &&
                    !eventLocalDate(e).isAfter(to),
              )
              .length,
        );
        if (habit.period == PeriodType.once &&
            habit.type == HabitType.goal &&
            valid.length >= habit.target) {
          final completion = eventLocalDate(valid[habit.target - 1]);
          expect(
            summary.oneTimeCompletedCount,
            !completion.isBefore(from) && !completion.isAfter(to) ? 1 : 0,
          );
        } else {
          expect(summary.oneTimeCompletedCount, 0);
        }
        var cycles = 0;
        var met = 0;
        for (var n = created; n < end && habit.period != PeriodType.once; n++) {
          final last = day(n);
          if (last.isBefore(from) ||
              !isHabitScheduledOn(habit, last) ||
              habit.isArchived && n >= 89) {
            continue;
          }
          final key = cycleKeyFor(habit.period, last);
          final first = cycleStartDate(habit.period, key);
          if (cycleEndDate(habit.period, key) != last ||
              first.isBefore(day(created)) ||
              intersectsHabitPause(habit, first, last)) {
            continue;
          }
          cycles++;
          final count = countForEvents(valid, 1, key);
          if (habit.type == HabitType.goal
              ? count >= habit.target
              : count <= habit.target) {
            met++;
          }
        }
        expect(
          (summary.endedCycleCount, summary.metCycleCount),
          (cycles, met),
          reason: 'trial $trial, width $width',
        );
        expect(index.trend(startDate: from, endDate: to), [
          for (var n = end - width + 1; n < end; n++) daily[day(n)] ?? 0,
        ]);
      }
    }
  });
}
