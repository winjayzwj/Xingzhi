import 'package:flutter_test/flutter_test.dart';
import 'package:xingzhi/domain/cycle.dart';
import 'package:xingzhi/domain/models.dart';
import 'package:xingzhi/domain/review_rules.dart';

Habit _goal({
  int id = 1,
  int target = 1,
  DateTime? created,
  DateTime? archived,
  List<int> weekdays = const [1, 2, 3, 4, 5, 6, 7],
  PeriodType period = PeriodType.daily,
  HabitType type = HabitType.goal,
}) {
  final date = created ?? DateTime(2026, 10, 1);
  return Habit(
    id: id,
    name: '阅读',
    type: type,
    period: period,
    target: target,
    weekdays: weekdays,
    createdAt: date.millisecondsSinceEpoch,
    updatedAt: date.millisecondsSinceEpoch,
    archivedAt: archived?.millisecondsSinceEpoch,
  );
}

HabitEvent _event(Habit habit, DateTime day, {int? id, String note = ''}) =>
    HabitEvent(
      id: id,
      habitId: habit.id!,
      occurredAtEpochMillis: DateTime(2026, 10, 31).millisecondsSinceEpoch,
      cycleKey: cycleKeyFor(habit.period, day),
      localDate: dateKeyLocal(day),
      note: note,
    );

void main() {
  group('本周每日目标复盘', () {
    test('按周一到昨天与上周相同星期比较，今天及未来不提前结算', () {
      final goal = _goal(target: 2);
      final review = weeklyGoalReview(
        habits: [goal],
        events: [
          _event(goal, DateTime(2026, 10, 26)),
          _event(goal, DateTime(2026, 10, 26)),
          _event(goal, DateTime(2026, 10, 27)),
          _event(goal, DateTime(2026, 10, 28)),
          _event(goal, DateTime(2026, 10, 28)),
          _event(goal, DateTime(2026, 10, 29)),
          _event(goal, DateTime(2026, 10, 29)),
          _event(goal, DateTime(2026, 10, 19)),
          _event(goal, DateTime(2026, 10, 19)),
          _event(goal, DateTime(2026, 10, 23)),
          _event(goal, DateTime(2026, 10, 23)),
        ],
        localNow: DateTime(2026, 10, 28, 12),
      );
      expect(review.currentStart, DateTime(2026, 10, 26));
      expect(review.currentEnd, DateTime(2026, 10, 27));
      expect(review.previousStart, DateTime(2026, 10, 19));
      expect(review.previousEnd, DateTime(2026, 10, 20));
      expect(review.scheduledCount, 2);
      expect(review.completedCount, 1);
      expect(review.previousCompletedCount, 1);
      expect(review.completedDelta, 0);
    });

    test('固定比较同一批目标：新建、归档、每周、一次性及律己不混入', () {
      final goal = _goal();
      final habits = [
        goal,
        _goal(id: 2, created: DateTime(2026, 10, 20)),
        _goal(id: 3, archived: DateTime(2026, 10, 27)),
        _goal(id: 4, period: PeriodType.weekly),
        _goal(id: 5, period: PeriodType.once),
        _goal(id: 6, type: HabitType.quota),
      ];
      final review = weeklyGoalReview(
        habits: habits,
        events: [
          for (final habit in habits) _event(habit, DateTime(2026, 10, 26)),
        ],
        localNow: DateTime(2026, 10, 28),
      );
      expect(review.eligibleHabitCount, 1);
      expect(review.scheduledCount, 2);
      expect(review.completedCount, 1);
      expect(review.previousCompletedCount, 0);
      expect(review.completedDelta, 1);
    });

    test('仅计划日进入分母，超额记录不重复计算完成', () {
      final goal = _goal(weekdays: [DateTime.monday, DateTime.wednesday]);
      final review = weeklyGoalReview(
        habits: [goal],
        events: [
          _event(goal, DateTime(2026, 10, 26)),
          _event(goal, DateTime(2026, 10, 26)),
          _event(goal, DateTime(2026, 10, 27)),
        ],
        localNow: DateTime(2026, 10, 28),
      );
      expect(review.scheduledCount, 1);
      expect(review.completedCount, 1);
      expect(review.currentRatePercent, 100);
      expect(review.previousRatePercent, 0);
    });

    test('周一及无可比较计划日不产生零完成率或虚构变化', () {
      for (final now in [DateTime(2026, 10, 26), DateTime(2026, 10, 28)]) {
        final review = weeklyGoalReview(
          habits: [
            _goal(weekdays: [DateTime.friday]),
          ],
          events: const [],
          localNow: now,
        );
        expect(review.hasComparison, isFalse);
        expect(review.currentRatePercent, isNull);
        expect(review.previousRatePercent, isNull);
      }
    });

    test('ISO 年份切换仍按自然日对齐两周', () {
      final goal = _goal(created: DateTime(2025, 12, 1));
      final review = weeklyGoalReview(
        habits: [goal],
        events: [_event(goal, DateTime(2025, 12, 29))],
        localNow: DateTime(2026, 1, 1),
      );
      expect(review.currentStart, DateTime(2025, 12, 29));
      expect(review.previousEnd, DateTime(2025, 12, 24));
      expect(review.scheduledCount, 3);
      expect(review.completedCount, 1);
    });
  });

  group('日期流水', () {
    test('按保存的本地日找真实流水，保留备注和归档项，按写入时间倒序', () {
      final day = DateTime(2026, 10, 26);
      final earlier = _event(_goal(), day, id: 1, note: '纸质书');
      final later = earlier.copyWith(id: 2, note: '补记');
      final other = _event(_goal(id: 2), DateTime(2026, 10, 27));
      expect(
        recordsForReviewDay([earlier, other, later], day).map((e) => e.id),
        [2, 1],
      );
      expect(
        recordsForReviewDay([earlier, other, later], day).first.note,
        '补记',
      );
      expect(
        recordsForReviewDay([earlier, other], DateTime(2026, 10, 25)),
        isEmpty,
      );
    });
  });
}
