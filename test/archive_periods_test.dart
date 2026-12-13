import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:xingzhi/domain/backup_rules.dart';
import 'package:xingzhi/domain/cycle.dart';
import 'package:xingzhi/domain/habit_rules.dart';
import 'package:xingzhi/domain/models.dart';
import 'package:xingzhi/domain/review_rules.dart';
import 'package:xingzhi/domain/stats_rules.dart';

Habit habit({
  PeriodType period = PeriodType.daily,
  HabitType type = HabitType.goal,
  DateTime? since,
}) {
  final created = (since ?? DateTime(2026, 11, 7)).millisecondsSinceEpoch;
  return Habit(
    id: 1,
    name: '计划',
    period: period,
    type: type,
    target: 1,
    createdAt: created,
    updatedAt: created,
  );
}

HabitEvent recorded(DateTime day, int id) => HabitEvent(
  id: id,
  habitId: 1,
  cycleKey: dateKeyLocal(day),
  occurredAtEpochMillis: day.millisecondsSinceEpoch,
  localDate: dateKeyLocal(day),
);

void main() {
  test('跨日恢复排除归档日，恢复日可以打卡，连续天数跳过暂停', () {
    final archived = changeArchiveStatus(habit(), true, DateTime(2026, 11, 9));
    expect(
      changeArchiveStatus(archived, true, DateTime(2026, 11, 10)).archivedAt,
      archived.archivedAt,
    );
    final resumed = changeArchiveStatus(
      archived,
      false,
      DateTime(2026, 11, 10),
    );
    expect(resumed.pausedPeriods.single.toJson(), {
      'start': '2026-11-09',
      'end': '2026-11-10',
    });
    final today = DateTime(2026, 11, 11);
    final events = [
      for (final day in [7, 8, 10]) recorded(DateTime(2026, 11, day), day),
    ];
    expect(
      () => validateRecordDay(resumed, DateTime(2026, 11, 9), today),
      throwsArgumentError,
    );
    expect(
      () => validateRecordDay(resumed, DateTime(2026, 11, 10), today),
      returnsNormally,
    );
    final stats = computeStats(
      habits: [resumed],
      events: events,
      localNow: today,
    );
    expect(stats.goalEndedCycles, 3);
    expect(stats.goalMetCycles, 3);
    expect(stats.summaries.single.streak.current, 3);
    expect(
      currentGoalStreak(habits: [resumed], events: events, localNow: today),
      3,
    );
    final quotas = computeStats(
      habits: [resumed.copyWith(type: HabitType.quota)],
      events: [],
      localNow: today,
    );
    expect(quotas.quotaHeldCycles, 3);
    final sameDay = changeArchiveStatus(
      changeArchiveStatus(resumed, true, today),
      false,
      today,
    );
    expect(sameDay.pausedPeriods.length, 1);
  });

  test('周和月内只要发生跨日暂停，该周期不计入分母和连续完成', () {
    for (final period in [PeriodType.weekly, PeriodType.monthly]) {
      final base = habit(
        period: period,
        type: HabitType.quota,
        since: DateTime(2026, 10, 1),
      );
      final resumed = changeArchiveStatus(
        changeArchiveStatus(base, true, DateTime(2026, 11, 9)),
        false,
        DateTime(2026, 11, 10),
      );
      final stats = computeStats(
        habits: [resumed],
        events: [],
        localNow: DateTime(2026, 12, 2),
        startDate: DateTime(2026, 11, 1),
        endDate: DateTime(2026, 11, 30),
      );
      expect(stats.quotaEndedCycles, period == PeriodType.weekly ? 4 : 0);
    }
  });

  test('两周对比保留双方均在执行的相同星期', () {
    final base = habit(since: DateTime(2026, 10, 1));
    final resumed = changeArchiveStatus(
      changeArchiveStatus(base, true, DateTime(2026, 11, 9)),
      false,
      DateTime(2026, 11, 10),
    );
    final review = weeklyGoalReview(
      habits: [resumed],
      events: [
        for (final day in [10, 16, 17]) recorded(DateTime(2026, 11, day), day),
      ],
      localNow: DateTime(2026, 11, 18),
    );
    expect(review.scheduledCount, 1);
    expect(review.completedCount, 1);
    expect(review.previousCompletedCount, 1);
  });

  test('旧备份兼容，归档中的备份可恢复，非法暂停区间拒绝导入', () {
    final base = habit();
    final archived = changeArchiveStatus(base, true, DateTime(2026, 11, 9));
    final backup = HabitBackup(
      habits: [archived],
      events: [],
      reminders: [],
      preferences: const Preferences(),
      exportedAt: archived.updatedAt,
    );
    final data = jsonDecode(encodeBackup(backup));
    expect(
      decodeBackup(jsonEncode(data)).habits.single.pausedPeriods.single.end,
      isNull,
    );
    data['habits'][0].remove('pausedPeriods');
    final legacy = decodeBackup(jsonEncode(data)).habits.single;
    expect(
      changeArchiveStatus(
        legacy,
        false,
        DateTime(2026, 11, 10),
      ).pausedPeriods.single.start,
      '2026-11-09',
    );
    data['habits'][0]['pausedPeriods'] = [
      {'start': '2026-11-10', 'end': '2026-11-09'},
    ];
    expect(() => decodeBackup(jsonEncode(data)), throwsFormatException);
  });
}
