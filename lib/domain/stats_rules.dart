import 'cycle.dart';
import 'models.dart';

class HabitStatSummary {
  const HabitStatSummary({
    required this.habit,
    required this.endedCycleCount,
    required this.metCycleCount,
    required this.recordCount,
    required this.oneTimeCompletedCount,
  });

  final Habit habit;
  final int endedCycleCount;
  final int metCycleCount;
  final int recordCount;
  final int oneTimeCompletedCount;
}

class OverallStats {
  const OverallStats({
    required this.goalEndedCycles,
    required this.goalMetCycles,
    required this.quotaEndedCycles,
    required this.quotaHeldCycles,
    required this.totalRecords,
    required this.oneTimeGoalCompletedCount,
    required this.summaries,
  });

  final int goalEndedCycles;
  final int goalMetCycles;
  final int quotaEndedCycles;
  final int quotaHeldCycles;
  final int totalRecords;
  final int oneTimeGoalCompletedCount;
  final List<HabitStatSummary> summaries;

  bool get goalDenominatorZero => goalEndedCycles == 0;
  bool get quotaDenominatorZero => quotaEndedCycles == 0;

  int? get goalRatePercent {
    if (goalDenominatorZero) return null;
    return (goalMetCycles * 100 / goalEndedCycles).round();
  }

  int? get quotaRatePercent {
    if (quotaDenominatorZero) return null;
    return (quotaHeldCycles * 100 / quotaEndedCycles).round();
  }
}

int currentGoalStreak({
  required List<Habit> habits,
  required List<HabitEvent> events,
  required DateTime localNow,
}) {
  final dailyGoals = habits
      .where(
        (habit) =>
            habit.type == HabitType.goal && habit.period == PeriodType.daily,
      )
      .toList();
  var streak = 0;
  for (var offset = 0; ; offset++) {
    final day = dateOnly(localNow).subtract(Duration(days: offset));
    final key = dateKeyLocal(day);
    final complete =
        dailyGoals.isNotEmpty &&
        dailyGoals.every((habit) {
          final count = events
              .where(
                (event) => event.habitId == habit.id && event.cycleKey == key,
              )
              .length;
          return count >= habit.effectiveTarget;
        });
    if (!complete) return streak;
    streak++;
  }
}

List<int> dailyRecordTrend(
  List<HabitEvent> events,
  DateTime localNow, {
  int days = 7,
}) {
  if (days < 1) return const [];
  final end = dateOnly(localNow);
  return [
    for (var offset = days - 1; offset >= 0; offset--)
      events
          .where(
            (event) =>
                dateOnly(
                  DateTime.fromMillisecondsSinceEpoch(
                    event.occurredAtEpochMillis,
                  ),
                ) ==
                end.subtract(Duration(days: offset)),
          )
          .length,
  ];
}

OverallStats computeStats({
  required List<Habit> habits,
  required List<HabitEvent> events,
  required DateTime localNow,
  required int windowDays,
}) {
  final windowStart = windowStartFor(localNow, windowDays);
  final windowEnd = windowEndFor(localNow);
  final stats = <HabitStatSummary>[];

  var goalEnded = 0;
  var goalMet = 0;
  var quotaEnded = 0;
  var quotaHeld = 0;
  var oneTimeCompleted = 0;
  var totalRecords = 0;

  for (final habit in habits) {
    final habitEvents = events.where((e) => e.habitId == habit.id).toList();
    final recordCount = habitEvents
        .where(
          (e) => eventInWindow(e.occurredAtEpochMillis, windowStart, windowEnd),
        )
        .length;
    totalRecords += recordCount;

    if (habit.period == PeriodType.once) {
      final completedInWindow =
          habit.type == HabitType.goal &&
          habitEvents.any(
            (e) =>
                eventInWindow(e.occurredAtEpochMillis, windowStart, windowEnd),
          );
      final completedOnce = completedInWindow ? 1 : 0;
      oneTimeCompleted += completedOnce;
      stats.add(
        HabitStatSummary(
          habit: habit,
          endedCycleCount: 0,
          metCycleCount: 0,
          recordCount: recordCount,
          oneTimeCompletedCount: completedOnce,
        ),
      );
      continue;
    }

    final keys = endedCycleKeysFor(
      period: habit.period,
      createdAtLocal: DateTime.fromMillisecondsSinceEpoch(habit.createdAt),
      localNow: localNow,
      windowDays: windowDays,
    );
    var met = 0;
    for (final key in keys) {
      final count = habitEvents.where((e) => e.cycleKey == key).length;
      if (habit.type == HabitType.goal && count >= habit.effectiveTarget) {
        met++;
      } else if (habit.type == HabitType.quota &&
          count <= habit.effectiveTarget) {
        met++;
      }
    }

    if (habit.type == HabitType.goal) {
      goalEnded += keys.length;
      goalMet += met;
    } else {
      quotaEnded += keys.length;
      quotaHeld += met;
    }

    stats.add(
      HabitStatSummary(
        habit: habit,
        endedCycleCount: keys.length,
        metCycleCount: met,
        recordCount: recordCount,
        oneTimeCompletedCount: 0,
      ),
    );
  }

  stats.sort((a, b) {
    final byName = a.habit.name.compareTo(b.habit.name);
    return byName != 0 ? byName : (a.habit.id ?? 0).compareTo(b.habit.id ?? 0);
  });

  return OverallStats(
    goalEndedCycles: goalEnded,
    goalMetCycles: goalMet,
    quotaEndedCycles: quotaEnded,
    quotaHeldCycles: quotaHeld,
    totalRecords: totalRecords,
    oneTimeGoalCompletedCount: oneTimeCompleted,
    summaries: stats,
  );
}
