import 'package:flutter_test/flutter_test.dart';
import 'package:xingzhi/domain/habit_rules.dart';
import 'package:xingzhi/domain/models.dart';

void main() {
  final created = DateTime(2026, 10, 1).millisecondsSinceEpoch;
  final habit = Habit(
    id: 1,
    name: '步行',
    type: HabitType.goal,
    period: PeriodType.daily,
    target: 1,
    weekdays: const [1, 3, 5],
    createdAt: created,
    updatedAt: created,
  );
  test('星期计划跳过休息日与创建前日期', () {
    expect(isHabitScheduledOn(habit, DateTime(2026, 10, 14)), isTrue);
    expect(isHabitScheduledOn(habit, DateTime(2026, 10, 15)), isFalse);
    expect(isHabitScheduledOn(habit, DateTime(2026, 9, 30)), isFalse);
  });
  test('日期固定保存，时间戳不能因当前时区重新分类', () {
    final event = HabitEvent(
      habitId: 1,
      occurredAtEpochMillis: DateTime.utc(
        2026,
        10,
        13,
        23,
      ).millisecondsSinceEpoch,
      cycleKey: '2026-10-13',
      localDate: '2026-10-13',
    );
    expect(eventLocalDate(event), DateTime(2026, 10, 13));
  });

  test('v1周月流水跨时区回填不会越出原来保存的周期', () {
    final weekly = HabitEvent(
      habitId: 1,
      occurredAtEpochMillis: DateTime(
        2026,
        10,
        12,
        0,
        30,
      ).millisecondsSinceEpoch,
      cycleKey: '2026-W41',
    );
    final monthly = HabitEvent(
      habitId: 1,
      occurredAtEpochMillis: DateTime(
        2026,
        10,
        1,
        0,
        30,
      ).millisecondsSinceEpoch,
      cycleKey: '2026-09',
    );
    expect(eventLocalDate(weekly), DateTime(2026, 10, 11));
    expect(eventLocalDate(monthly), DateTime(2026, 9, 30));
  });
}
