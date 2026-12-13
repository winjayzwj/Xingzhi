import 'package:flutter_test/flutter_test.dart';
import 'package:xingzhi/domain/cycle.dart';
import 'package:xingzhi/domain/goal_day_summary.dart';
import 'package:xingzhi/domain/models.dart';

Habit goal(
  int id,
  DateTime created, {
  int target = 1,
  List<int> weekdays = const [1, 2, 3, 4, 5, 6, 7],
  HabitType type = HabitType.goal,
  PeriodType period = PeriodType.daily,
  int? archivedAt,
}) => Habit(
  id: id,
  name: '阅读 $id',
  type: type,
  period: period,
  target: target,
  weekdays: weekdays,
  archivedAt: archivedAt,
  createdAt: created.millisecondsSinceEpoch,
  updatedAt: created.millisecondsSinceEpoch,
);
HabitEvent event(int id, DateTime day, {String? key}) => HabitEvent(
  habitId: id,
  occurredAtEpochMillis: day.millisecondsSinceEpoch,
  localDate: dateKeyLocal(day),
  cycleKey: key ?? dateKeyLocal(day),
);

void main() {
  final monday = DateTime(2026, 10, 26);
  test('节律只统计每日目标，排除创建前、休息日和归档项', () {
    final habits = [
      goal(1, monday, weekdays: [1, 3, 5]),
      goal(2, DateTime(2026, 10, 28)),
      goal(3, monday, type: HabitType.quota),
      goal(4, monday, period: PeriodType.weekly),
      goal(5, monday, archivedAt: monday.millisecondsSinceEpoch),
    ];
    expect(
      summarizeGoalDay(
        habits: habits,
        events: [],
        day: DateTime(2026, 10, 25),
      ).planned,
      0,
    );
    expect(
      summarizeGoalDay(habits: habits, events: [], day: monday).planned,
      1,
    );
    expect(
      summarizeGoalDay(
        habits: habits,
        events: [],
        day: DateTime(2026, 10, 27),
      ).planned,
      0,
    );
    expect(
      summarizeGoalDay(
        habits: habits,
        events: [],
        day: DateTime(2026, 10, 28),
      ).planned,
      2,
    );
  });
  test('按已保存周期计算，超额记录不让进度超过100%', () {
    final summary = summarizeGoalDay(
      habits: [goal(1, monday, target: 2), goal(2, monday)],
      events: [
        event(1, monday),
        event(1, monday),
        event(1, monday),
        event(2, monday, key: '2026-10-25'),
      ],
      day: monday,
    );
    expect(summary.planned, 2);
    expect(summary.completed, 1);
    expect(summary.progress, closeTo(0.5, 0.001));
    expect(summary.items.first.count, 3);
  });
  test('进度按习惯平均，休息日没有虚构达成', () {
    expect(summarizeGoalDay(habits: [], events: [], day: monday).progress, 0);
    final summary = summarizeGoalDay(
      habits: [goal(1, monday, target: 10), goal(2, monday)],
      events: [event(2, monday)],
      day: monday,
    );
    expect(summary.progress, 0.5);
  });
}
