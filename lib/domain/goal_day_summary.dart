import 'cycle.dart';
import 'habit_rules.dart';
import 'models.dart';

class GoalDaySummary {
  const GoalDaySummary(this.day, this.items);
  final DateTime day;
  final List<HabitCycleState> items;
  int get planned => items.length;
  int get completed => items.where((item) => item.completed).length;
  double get progress => items.isEmpty
      ? 0
      : items.fold<double>(
              0,
              (sum, item) => sum + (item.count / item.target).clamp(0, 1),
            ) /
            items.length;
}

/// A daily-goal snapshot using saved cycle keys and the current weekday plan.
GoalDaySummary summarizeGoalDay({
  required List<Habit> habits,
  required List<HabitEvent> events,
  required DateTime day,
}) {
  final date = dateOnly(day);
  final planned = habits.where(
    (habit) =>
        habit.type == HabitType.goal &&
        habit.period == PeriodType.daily &&
        !habit.isArchived &&
        !dateOnly(DateTime.fromMillisecondsSinceEpoch(habit.createdAt))
            .isAfter(date) &&
        isHabitScheduledOn(habit, date),
  );
  return GoalDaySummary(date, [
    for (final habit in planned) currentStateFor(habit, events, date),
  ]);
}
