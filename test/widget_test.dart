import 'package:flutter_test/flutter_test.dart';

import 'package:xingzhi/core/theme/habit_colors.dart';
import 'package:xingzhi/domain/cycle.dart';
import 'package:xingzhi/domain/habit_rules.dart';
import 'package:xingzhi/domain/models.dart';
import 'package:xingzhi/domain/reminder_rules.dart';
import 'package:xingzhi/domain/stats_rules.dart';

void main() {
  final createdAt = DateTime(2026, 8, 1).millisecondsSinceEpoch;

  Habit habit({
    HabitType type = HabitType.goal,
    int target = 3,
    PeriodType period = PeriodType.daily,
    ThresholdMode thresholdMode = ThresholdMode.auto,
    int? fixedThreshold,
    String colorToken = 'blue',
  }) => Habit(
    id: 1,
    name: '测试习惯',
    type: type,
    period: period,
    target: target,
    colorToken: colorToken,
    thresholdMode: thresholdMode,
    fixedThreshold: fixedThreshold,
    createdAt: createdAt,
    updatedAt: createdAt,
  );

  test('周期键使用本地自然日与周一周起始', () {
    expect(cycleKeyFor(PeriodType.daily, DateTime(2026, 9, 1)), '2026-09-01');
    expect(cycleKeyFor(PeriodType.weekly, DateTime(2026, 9, 6)), '2026-W36');
    expect(cycleKeyFor(PeriodType.monthly, DateTime(2026, 9, 1)), '2026-09');
    expect(cycleKeyFor(PeriodType.once, DateTime(2026, 9, 1)), 'once');
  });

  test('目标完成后禁止继续记录，律己允许超额', () {
    final now = DateTime(2026, 9, 1);
    final goal = habit();
    final events = [
      for (var i = 0; i < 3; i++)
        HabitEvent(
          habitId: 1,
          occurredAtEpochMillis: now.millisecondsSinceEpoch + i,
          cycleKey: '2026-09-01',
        ),
    ];
    expect(allowsRecord(currentStateFor(goal, events, now)), isFalse);

    final quota = habit(type: HabitType.quota, target: 1);
    final quotaState = currentStateFor(quota, [
      ...events,
      HabitEvent(
        habitId: 1,
        occurredAtEpochMillis: now.millisecondsSinceEpoch + 4,
        cycleKey: '2026-09-01',
      ),
    ], now);
    expect(quotaState.remaining, -3);
    expect(quotaState.quotaStatus, QuotaStatus.over);
    expect(allowsRecord(quotaState), isTrue);
  });

  test('自动阈值为额度的 20% 向上取整，且只在跨入时预警', () {
    final quota = habit(type: HabitType.quota, target: 6);
    expect(automaticThreshold(6), 2);
    expect(
      shouldWarnOnRecord(
        habit: quota,
        events: [
          HabitEvent(
            habitId: 1,
            occurredAtEpochMillis: 1,
            cycleKey: '2026-09-01',
          ),
          HabitEvent(
            habitId: 1,
            occurredAtEpochMillis: 2,
            cycleKey: '2026-09-01',
          ),
          HabitEvent(
            habitId: 1,
            occurredAtEpochMillis: 3,
            cycleKey: '2026-09-01',
          ),
        ],
        cycleKey: '2026-09-01',
      ),
      isTrue,
    );
    expect(
      shouldWarnOnRecord(
        habit: quota.copyWith(lastWarnedCycleKey: '2026-09-01'),
        events: const [],
        cycleKey: '2026-09-01',
      ),
      isFalse,
    );
  });

  test('新增页提供八种指定标识色', () {
    expect(habitColorOptions.map((item) => item.value).toList(), const [
      0xFFAFC3A8,
      0xFFA6D3F2,
      0xFFF7D78C,
      0xFFE7EEFB,
      0xFF2B98BA,
      0xFFFFD46A,
      0xFFF8763F,
      0xFF97D4E7,
    ]);
  });

  test('提醒时间会过滤非法值、去重并排序', () {
    expect(normalizeReminderMinutes([600, -1, 60, 600, 1440]), [60, 600]);
  });

  test('统计规则计算连续达成天数与七日记录趋势', () {
    final habit = Habit(
      id: 7,
      name: '每日阅读',
      type: HabitType.goal,
      period: PeriodType.daily,
      target: 1,
      createdAt: DateTime(2026, 9, 1).millisecondsSinceEpoch,
      updatedAt: DateTime(2026, 9, 1).millisecondsSinceEpoch,
    );
    final days = [
      DateTime(2026, 9, 12),
      DateTime(2026, 9, 13),
      DateTime(2026, 9, 14),
    ];
    final events = [
      for (final day in days)
        HabitEvent(
          habitId: 7,
          occurredAtEpochMillis: day.millisecondsSinceEpoch,
          cycleKey: dateKeyLocal(day),
        ),
    ];
    expect(
      currentGoalStreak(habits: [habit], events: events, localNow: days.last),
      3,
    );
    expect(dailyRecordTrend(events, DateTime(2026, 9, 14), days: 7), [
      0,
      0,
      0,
      0,
      1,
      1,
      1,
    ]);
  });
}
