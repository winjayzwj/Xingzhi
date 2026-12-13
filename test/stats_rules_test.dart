import 'dart:collection';

import 'package:flutter_test/flutter_test.dart';
import 'package:xingzhi/domain/cycle.dart';
import 'package:xingzhi/domain/models.dart';
import 'package:xingzhi/domain/stats_rules.dart';

Habit _habit({
  int id = 1,
  HabitType type = HabitType.goal,
  PeriodType period = PeriodType.daily,
  int target = 1,
  DateTime? created,
  List<int> weekdays = const [1, 2, 3, 4, 5, 6, 7],
  DateTime? archived,
}) {
  final epoch = (created ?? DateTime(2026, 10, 1)).millisecondsSinceEpoch;
  return Habit(
    id: id,
    name: '阅读',
    type: type,
    period: period,
    target: target,
    createdAt: epoch,
    updatedAt: epoch,
    weekdays: weekdays,
    archivedAt: archived?.millisecondsSinceEpoch,
  );
}

List<HabitEvent> _records(
  Habit habit,
  DateTime day, {
  int count = 1,
  DateTime? timestamp,
}) => [
  for (var i = 0; i < count; i++)
    HabitEvent(
      habitId: habit.id!,
      occurredAtEpochMillis: (timestamp ?? day).millisecondsSinceEpoch + i,
      cycleKey: cycleKeyFor(habit.period, day),
      localDate: dateKeyLocal(day),
    ),
];

class _ReadCountingEvents extends ListBase<HabitEvent> {
  _ReadCountingEvents(this.values);
  final List<HabitEvent> values;
  int reads = 0;

  @override
  int get length => values.length;
  @override
  set length(int value) => throw UnsupportedError('Read-only fixture');
  @override
  HabitEvent operator [](int index) {
    reads++;
    return values[index];
  }

  @override
  void operator []=(int index, HabitEvent value) =>
      throw UnsupportedError('Read-only fixture');
}

void main() {
  test('多习惯多年流水只线性读取，不逐习惯或逐日重扫', () {
    final start = DateTime(2025, 10, 15);
    final habits = [
      for (var id = 1; id <= 50; id++)
        _habit(id: id, target: 2, created: start),
    ];
    final records = _ReadCountingEvents([
      for (final habit in habits)
        for (var day = 0; day < 365; day++)
          ..._records(
            habit,
            DateTime(start.year, start.month, start.day + day),
            count: 2,
          ),
    ]);
    final stats = computeStats(
      habits: habits,
      events: records,
      localNow: DateTime(2026, 10, 14),
      windowDays: 30,
    );
    expect(stats.totalRecords, 3000);
    expect(stats.goalEndedCycles, 1450);
    expect(stats.goalMetCycles, 1450);
    expect(
      stats.summaries.every(
        (summary) =>
            summary.streak.current == 365 && summary.streak.longest == 365,
      ),
      isTrue,
    );
    expect(records.reads, lessThanOrEqualTo(records.length * 2));
    records.reads = 0;
    expect(
      habitStreak(
        habit: habits.first,
        events: records,
        localNow: DateTime(2026, 10, 14),
      ).current,
      365,
    );
    expect(records.reads, lessThanOrEqualTo(records.length * 2));
  });
  group('统计分母和一次性完成', () {
    test('调整星期计划后仍保留历史流水量，休息日不进入分母', () {
      final habit = _habit(created: DateTime(2026, 10, 5), weekdays: [1, 3, 5]);
      final records = _records(habit, DateTime(2026, 10, 6));
      final stats = computeStats(
        habits: [habit],
        events: records,
        localNow: DateTime(2026, 10, 10),
        startDate: DateTime(2026, 10, 5),
        endDate: DateTime(2026, 10, 9),
      );
      expect(stats.goalEndedCycles, 3);
      expect(stats.totalRecords, 1);
      expect(stats.summaries.single.recordCount, 1);
      expect(stats.goalMetCycles, 0);
      expect(dailyRecordTrend(records, DateTime(2026, 10, 9), days: 5), [
        0,
        1,
        0,
        0,
        0,
      ]);
    });
    test('创建于周中、月中的首个不完整周期不进入分母', () {
      final weekly = _habit(
        period: PeriodType.weekly,
        created: DateTime(2026, 10, 7),
      );
      final monthly = _habit(
        id: 2,
        period: PeriodType.monthly,
        created: DateTime(2026, 9, 15),
      );
      final stats = computeStats(
        habits: [weekly, monthly],
        events: const [],
        localNow: DateTime(2026, 10, 14),
        windowDays: 90,
      );
      expect(stats.goalEndedCycles, 0);
      expect(stats.goalRatePercent, isNull);
      expect(stats.summaries.every((s) => s.endedCycleCount == 0), isTrue);
    });

    test('一次性目标必须达到次数，不是一条记录就完成', () {
      final habit = _habit(period: PeriodType.once, target: 3);
      final stats = computeStats(
        habits: [habit],
        events: _records(habit, DateTime(2026, 10, 12)),
        localNow: DateTime(2026, 10, 14),
        windowDays: 7,
      );
      expect(stats.totalRecords, 1);
      expect(stats.oneTimeGoalCompletedCount, 0);
      expect(stats.goalRatePercent, isNull);
    });

    test('一次性按达到目标那天归属窗口，累计可跨窗口', () {
      final habit = _habit(period: PeriodType.once, target: 3);
      final records = [
        ..._records(habit, DateTime(2026, 10, 3), count: 2),
        ..._records(habit, DateTime(2026, 10, 12)),
      ];
      final stats = computeStats(
        habits: [habit],
        events: records.reversed.toList(),
        localNow: DateTime(2026, 10, 14),
        windowDays: 7,
      );
      expect(stats.totalRecords, 1);
      expect(stats.oneTimeGoalCompletedCount, 1);
      final earlier = computeStats(
        habits: [habit],
        events: records,
        localNow: DateTime(2026, 10, 14),
        startDate: DateTime(2026, 10, 1),
        endDate: DateTime(2026, 10, 7),
      );
      expect(earlier.totalRecords, 2);
      expect(earlier.oneTimeGoalCompletedCount, 0);
    });

    test('每天只统计计划日，今天未结束，不含创建前记录', () {
      final habit = _habit(
        created: DateTime(2026, 10, 9),
        weekdays: [1, 2, 3, 4, 5],
      );
      final stats = computeStats(
        habits: [habit],
        events: [
          ..._records(habit, DateTime(2026, 10, 8)),
          ..._records(habit, DateTime(2026, 10, 9)),
          ..._records(habit, DateTime(2026, 10, 14)),
        ],
        localNow: DateTime(2026, 10, 14),
        windowDays: 7,
      );
      expect(stats.goalEndedCycles, 3); // 周五、周一、周二。
      expect(stats.goalMetCycles, 1);
      expect(stats.totalRecords, 2);
    });

    test('周完成率使用窗口内结束周期的全部记录', () {
      final habit = _habit(
        period: PeriodType.weekly,
        target: 3,
        created: DateTime(2026, 9, 28),
      );
      final stats = computeStats(
        habits: [habit],
        events: _records(habit, DateTime(2026, 10, 5), count: 3),
        localNow: DateTime(2026, 10, 14),
        startDate: DateTime(2026, 10, 10),
        endDate: DateTime(2026, 10, 11),
      );
      expect(stats.goalEndedCycles, 1);
      expect(stats.goalMetCycles, 1);
      expect(stats.totalRecords, 0);
    });

    test('律己等于额度算守住，超额失败，未结束周期不计', () {
      final habit = _habit(type: HabitType.quota, target: 2);
      final stats = computeStats(
        habits: [habit],
        events: [
          ..._records(habit, DateTime(2026, 10, 12), count: 2),
          ..._records(habit, DateTime(2026, 10, 13), count: 3),
          ..._records(habit, DateTime(2026, 10, 14), count: 10),
        ],
        localNow: DateTime(2026, 10, 14),
        startDate: DateTime(2026, 10, 12),
        endDate: DateTime(2026, 10, 14),
      );
      expect(stats.quotaEndedCycles, 2);
      expect(stats.quotaHeldCycles, 1);
      expect(stats.quotaRatePercent, 50);
    });

    test('归档当天及之后周期不进入统计，归档前历史保留', () {
      final habit = _habit(
        created: DateTime(2026, 10, 9),
        archived: DateTime(2026, 10, 12, 12),
      );
      final stats = computeStats(
        habits: [habit],
        events: _records(habit, DateTime(2026, 10, 11)),
        localNow: DateTime(2026, 10, 14),
        windowDays: 30,
      );
      expect(stats.goalEndedCycles, 3);
      expect(stats.goalMetCycles, 1);
    });

    test('归档于周中不结算尚未结束的周', () {
      final habit = _habit(
        period: PeriodType.weekly,
        created: DateTime(2026, 9, 28),
        archived: DateTime(2026, 10, 8),
      );
      final stats = computeStats(
        habits: [habit],
        events: const [],
        localNow: DateTime(2026, 10, 26),
        windowDays: 30,
      );
      expect(stats.goalEndedCycles, 1);
    });

    test('新范围与旧窗口结果相同，自定义末日不会结算当天', () {
      final habit = _habit();
      final now = DateTime(2026, 10, 14, 18);
      final records = _records(habit, DateTime(2026, 10, 12));
      final old = computeStats(
        habits: [habit],
        events: records,
        localNow: now,
        windowDays: 7,
      );
      final custom = computeStats(
        habits: [habit],
        events: records,
        localNow: now,
        startDate: DateTime(2026, 10, 8, 22),
        endDate: DateTime(2026, 10, 14, 1),
      );
      expect(custom.goalEndedCycles, old.goalEndedCycles);
      expect(custom.goalMetCycles, old.goalMetCycles);
      expect(custom.totalRecords, old.totalRecords);
    });

    test('一次性律己不产生完成率或连续', () {
      final habit = _habit(type: HabitType.quota, period: PeriodType.once);
      final stats = computeStats(
        habits: [habit],
        events: const [],
        localNow: DateTime(2026, 10, 14),
        windowDays: 30,
      );
      expect(stats.oneTimeGoalCompletedCount, 0);
      expect(stats.quotaRatePercent, isNull);
      expect(
        habitStreak(
          habit: habit,
          events: const [],
          localNow: DateTime(2026, 10, 14),
        ).current,
        0,
      );
    });
  });

  group('连续记录', () {
    test('今天目标未满仍保留昨天的连续，完成今天后加一', () {
      final habit = _habit(target: 2);
      final records = [
        ..._records(habit, DateTime(2026, 10, 12), count: 2),
        ..._records(habit, DateTime(2026, 10, 13), count: 2),
        ..._records(habit, DateTime(2026, 10, 14)),
      ];
      final now = DateTime(2026, 10, 14);
      final streak = habitStreak(habit: habit, events: records, localNow: now);
      expect(streak.current, 2);
      expect(streak.longest, 2);
      expect(
        currentGoalStreak(habits: [habit], events: records, localNow: now),
        2,
      );
      final completed = habitStreak(
        habit: habit,
        events: [...records, ..._records(habit, now)],
        localNow: now,
      );
      expect(completed.current, 3);
      expect(completed.longest, 3);
    });

    test('计划休息日跳过，最长保留早先连续，昨日失败断当前', () {
      final habit = _habit(weekdays: [1, 2, 3, 4, 5]);
      final records = [
        ..._records(habit, DateTime(2026, 10, 8)),
        ..._records(habit, DateTime(2026, 10, 9)),
        ..._records(habit, DateTime(2026, 10, 12)),
      ];
      final monday = habitStreak(
        habit: habit,
        events: records,
        localNow: DateTime(2026, 10, 12),
      );
      expect(monday.current, 3);
      expect(monday.longest, 3);
      final wednesday = habitStreak(
        habit: habit,
        events: records,
        localNow: DateTime(2026, 10, 14),
      );
      expect(wednesday.current, 0);
      expect(wednesday.longest, 3);
    });

    test('周/月以完整周期计，当前未满可保留上一周期', () {
      final weekly = _habit(
        period: PeriodType.weekly,
        created: DateTime(2026, 9, 28),
      );
      final weekStreak = habitStreak(
        habit: weekly,
        events: [
          ..._records(weekly, DateTime(2026, 9, 28)),
          ..._records(weekly, DateTime(2026, 10, 5)),
        ],
        localNow: DateTime(2026, 10, 14),
      );
      expect(weekStreak.current, 2);
      expect(weekStreak.longest, 2);
      final monthly = _habit(
        period: PeriodType.monthly,
        created: DateTime(2026, 8, 1),
      );
      final monthStreak = habitStreak(
        habit: monthly,
        events: [
          ..._records(monthly, DateTime(2026, 8, 10)),
          ..._records(monthly, DateTime(2026, 9, 10)),
        ],
        localNow: DateTime(2026, 10, 14),
      );
      expect(monthStreak.current, 2);
      expect(monthStreak.longest, 2);
    });

    test('跨 ISO 周年边界的连续按周一衔接', () {
      final habit = _habit(
        period: PeriodType.weekly,
        created: DateTime(2025, 12, 22),
      );
      final streak = habitStreak(
        habit: habit,
        events: [
          ..._records(habit, DateTime(2025, 12, 23)),
          ..._records(habit, DateTime(2025, 12, 30)),
        ],
        localNow: DateTime(2026, 1, 5),
      );
      expect(streak.current, 2);
      expect(streak.longest, 2);
    });

    test('律己今天超额也不提前破坏已结束周期连续', () {
      final habit = _habit(
        type: HabitType.quota,
        target: 2,
        created: DateTime(2026, 10, 12),
      );
      final records = [
        ..._records(habit, DateTime(2026, 10, 12), count: 2),
        ..._records(habit, DateTime(2026, 10, 14), count: 3),
      ];
      final before = habitStreak(
        habit: habit,
        events: records,
        localNow: DateTime(2026, 10, 14),
      );
      expect(before.current, 2);
      final after = habitStreak(
        habit: habit,
        events: records,
        localNow: DateTime(2026, 10, 15),
      );
      expect(after.current, 0);
      expect(after.longest, 2);
    });

    test('归档连续停在归档前，创建前和未来记录不改变结果', () {
      final habit = _habit(
        created: DateTime(2026, 10, 10),
        archived: DateTime(2026, 10, 12),
      );
      final streak = habitStreak(
        habit: habit,
        events: [
          ..._records(habit, DateTime(2026, 10, 9)),
          ..._records(habit, DateTime(2026, 10, 10)),
          ..._records(habit, DateTime(2026, 10, 11)),
          ..._records(habit, DateTime(2026, 10, 15)),
        ],
        localNow: DateTime(2026, 10, 14),
      );
      expect(streak.current, 2);
      expect(streak.longest, 2);
    });

    test('新建目标、未来目标及一次性没有虚构连续', () {
      for (final habit in [
        _habit(created: DateTime(2026, 10, 14)),
        _habit(created: DateTime(2026, 10, 15)),
        _habit(period: PeriodType.once),
      ]) {
        final streak = habitStreak(
          habit: habit,
          events: const [],
          localNow: DateTime(2026, 10, 14),
        );
        expect(streak.current, 0);
        expect(streak.longest, 0);
      }
    });
  });

  group('记录自然日', () {
    test('趋势与窗口使用固定 localDate，不随 epoch 日期重分类', () {
      final habit = _habit();
      final records = _records(
        habit,
        DateTime(2026, 10, 12),
        count: 2,
        timestamp: DateTime(2026, 10, 13, 2),
      );
      expect(dailyRecordTrend(records, DateTime(2026, 10, 14), days: 3), [
        2,
        0,
        0,
      ]);
      final stats = computeStats(
        habits: [habit],
        events: records,
        localNow: DateTime(2026, 10, 14),
        startDate: DateTime(2026, 10, 12),
        endDate: DateTime(2026, 10, 12),
      );
      expect(stats.totalRecords, 2);
      expect(stats.goalMetCycles, 1);
    });

    test('旧每日记录从 cycleKey 回填自然日，零/空趋势可用', () {
      final record = HabitEvent(
        habitId: 1,
        occurredAtEpochMillis: DateTime(2026, 10, 13).millisecondsSinceEpoch,
        cycleKey: '2026-10-12',
      );
      expect(dailyRecordTrend([record], DateTime(2026, 10, 14), days: 3), [
        1,
        0,
        0,
      ]);
      expect(
        dailyRecordTrend(const [], DateTime(2026, 10, 14), days: 0),
        isEmpty,
      );
      expect(dailyRecordTrend(const [], DateTime(2026, 10, 14), days: 1), [0]);
    });

    test('闰日、自定义范围两端包含记录，未来末日截到今天', () {
      final records = [
        ..._records(
          _habit(created: DateTime(2024, 2, 1)),
          DateTime(2024, 2, 29),
        ),
        ..._records(
          _habit(created: DateTime(2024, 2, 1)),
          DateTime(2024, 3, 1),
        ),
      ];
      expect(
        dailyRecordTrend(
          records,
          DateTime(2024, 3, 1),
          startDate: DateTime(2024, 2, 28),
          endDate: DateTime(2024, 3, 3),
        ),
        [0, 1, 1],
      );
    });
  });
}
