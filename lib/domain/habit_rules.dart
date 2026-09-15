import 'dart:math';

import 'cycle.dart';
import 'models.dart';

enum GoalStatus { notStarted, inProgress, completed }

enum QuotaStatus { sufficient, critical, zero, over }

class HabitCycleState {
  const HabitCycleState({
    required this.habit,
    required this.cycleKey,
    required this.count,
    required this.target,
    required this.threshold,
  });

  final Habit habit;
  final String cycleKey;
  final int count;
  final int target;
  final int threshold;

  int get remaining => target - count;

  bool get completed => habit.type == HabitType.goal ? count >= target : false;

  GoalStatus get goalStatus {
    if (habit.type != HabitType.goal) {
      throw StateError('goalStatus is only valid for goal habits');
    }
    if (count == 0) return GoalStatus.notStarted;
    if (count >= target) return GoalStatus.completed;
    return GoalStatus.inProgress;
  }

  QuotaStatus get quotaStatus {
    if (habit.type != HabitType.quota) {
      throw StateError('quotaStatus is only valid for quota habits');
    }
    if (remaining < 0) return QuotaStatus.over;
    if (remaining == 0) return QuotaStatus.zero;
    if (remaining <= threshold) return QuotaStatus.critical;
    return QuotaStatus.sufficient;
  }

  double get ratio {
    if (target <= 0) return 0;
    return count / target;
  }
}

int countForEvents(List<HabitEvent> events, int habitId, String cycleKey) {
  return events
      .where((e) => e.habitId == habitId && e.cycleKey == cycleKey)
      .length;
}

HabitEvent? latestEventForCycle(
  List<HabitEvent> events,
  int habitId,
  String cycleKey,
) {
  final matches =
      events
          .where((e) => e.habitId == habitId && e.cycleKey == cycleKey)
          .toList()
        ..sort((a, b) {
          final byTime = b.occurredAtEpochMillis.compareTo(
            a.occurredAtEpochMillis,
          );
          if (byTime != 0) return byTime;
          return (b.id ?? 0).compareTo(a.id ?? 0);
        });
  return matches.isEmpty ? null : matches.first;
}

int automaticThreshold(int target) {
  final safeTarget = target < 1 ? 1 : target;
  return max(1, (safeTarget / 5).ceil());
}

int effectiveThresholdFor(Habit habit) {
  final target = habit.effectiveTarget;
  if (habit.thresholdMode == ThresholdMode.auto) {
    return automaticThreshold(target);
  }
  final fixed = habit.fixedThreshold ?? automaticThreshold(target);
  return min(max(1, fixed), target);
}

HabitCycleState currentStateFor(
  Habit habit,
  List<HabitEvent> events,
  DateTime localNow,
) {
  final key = cycleKeyFor(habit.period, localNow);
  final count = countForEvents(events, habit.id ?? -1, key);
  return HabitCycleState(
    habit: habit,
    cycleKey: key,
    count: count,
    target: habit.effectiveTarget,
    threshold: effectiveThresholdFor(habit),
  );
}

bool shouldWarnOnRecord({
  required Habit habit,
  required List<HabitEvent> events,
  required String cycleKey,
}) {
  if (habit.type != HabitType.quota) return false;
  if (habit.lastWarnedCycleKey == cycleKey) return false;
  final before = countForEvents(events, habit.id ?? -1, cycleKey);
  final target = habit.effectiveTarget;
  final threshold = effectiveThresholdFor(habit);
  final remainingBefore = target - before;
  if (remainingBefore <= threshold) return false;
  return remainingBefore - 1 <= threshold;
}

bool allowsRecord(HabitCycleState state) {
  if (state.habit.type == HabitType.goal) {
    return !state.completed;
  }
  return true;
}

bool allowsUndo(HabitCycleState state) => state.count > 0;

bool reminderShouldBeActive({
  required Habit habit,
  required List<HabitEvent> events,
  required DateTime localNow,
}) {
  if (habit.type == HabitType.goal) {
    final state = currentStateFor(habit, events, localNow);
    return !state.completed;
  }
  return true;
}
