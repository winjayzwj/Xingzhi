import 'cycle.dart';
import 'habit_rules.dart';
import 'models.dart';

/// A like-for-like review of ended weekdays in this week and the previous week.
/// Only ongoing daily goals that existed before both periods are comparable.
/// Both periods use the current goal target and weekday plan, like other stats.
class WeeklyGoalReview {
  const WeeklyGoalReview({
    required this.currentStart,
    required this.currentEnd,
    required this.previousStart,
    required this.previousEnd,
    required this.eligibleHabitCount,
    required this.scheduledCount,
    required this.completedCount,
    required this.previousCompletedCount,
  });

  final DateTime currentStart;
  final DateTime currentEnd;
  final DateTime previousStart;
  final DateTime previousEnd;
  final int eligibleHabitCount;
  final int scheduledCount;
  final int completedCount;
  final int previousCompletedCount;

  bool get hasEndedDays => !currentEnd.isBefore(currentStart);
  bool get hasComparison => scheduledCount > 0;
  int get completedDelta => completedCount - previousCompletedCount;
  int? get currentRatePercent =>
      hasComparison ? (completedCount * 100 / scheduledCount).round() : null;
  int? get previousRatePercent => hasComparison
      ? (previousCompletedCount * 100 / scheduledCount).round()
      : null;
}

WeeklyGoalReview weeklyGoalReview({
  required List<Habit> habits,
  required List<HabitEvent> events,
  required DateTime localNow,
}) {
  final today = dateOnly(localNow);
  final start = mondayOfWeek(today);
  final end = DateTime(today.year, today.month, today.day - 1);
  final previousStart = DateTime(start.year, start.month, start.day - 7);
  final previousEnd = DateTime(end.year, end.month, end.day - 7);
  final comparable = habits.where((habit) {
    return habit.id != null &&
        habit.type == HabitType.goal &&
        habit.period == PeriodType.daily &&
        !habit.isArchived &&
        !dateOnly(DateTime.fromMillisecondsSinceEpoch(habit.createdAt))
            .isAfter(previousStart);
  }).toList();
  final counts = <(int, String), int>{};
  final from = dateKeyLocal(previousStart);
  final to = dateKeyLocal(end);
  for (final event in events) {
    if (event.cycleKey.compareTo(from) < 0 ||
        event.cycleKey.compareTo(to) > 0) {
      continue;
    }
    final key = (event.habitId, event.cycleKey);
    counts[key] = (counts[key] ?? 0) + 1;
  }
  var scheduled = 0;
  var currentMet = 0;
  var previousMet = 0;
  for (
    var day = start;
    !day.isAfter(end);
    day = DateTime(day.year, day.month, day.day + 1)
  ) {
    final previous = DateTime(day.year, day.month, day.day - 7);
    final dayKey = dateKeyLocal(day);
    final previousKey = dateKeyLocal(previous);
    for (final habit in comparable) {
      // Compare the same habit and weekday only when it was active in both weeks.
      if (!isHabitScheduledOn(habit, day) ||
          !isHabitScheduledOn(habit, previous)) {
        continue;
      }
      scheduled++;
      if ((counts[(habit.id!, dayKey)] ?? 0) >= habit.effectiveTarget) {
        currentMet++;
      }
      if ((counts[(habit.id!, previousKey)] ?? 0) >= habit.effectiveTarget) {
        previousMet++;
      }
    }
  }
  return WeeklyGoalReview(
    currentStart: start,
    currentEnd: end,
    previousStart: previousStart,
    previousEnd: previousEnd,
    eligibleHabitCount: comparable.length,
    scheduledCount: scheduled,
    completedCount: currentMet,
    previousCompletedCount: previousMet,
  );
}

/// Uses the saved local day rather than the timestamp of a later backfill.
List<HabitEvent> recordsForReviewDay(List<HabitEvent> events, DateTime day) {
  final date = dateOnly(day);
  return events.where((event) => eventLocalDate(event) == date).toList()
    ..sort((a, b) {
      final byTime = b.occurredAtEpochMillis.compareTo(a.occurredAtEpochMillis);
      return byTime != 0 ? byTime : (b.id ?? 0).compareTo(a.id ?? 0);
    });
}
