import 'dart:math';

import 'cycle.dart';
import 'models.dart';

enum GoalStatus { notStarted, inProgress, completed }

enum QuotaStatus { sufficient, critical, zero, over }

/// Uses the date captured when the event was written, even after travel.
DateTime eventLocalDate(HabitEvent event) {
  final saved =
      event.localDate ??
      (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(event.cycleKey)
          ? event.cycleKey
          : null);
  if (saved != null) return dateOnly(DateTime.parse(saved));
  final day = dateOnly(
    DateTime.fromMillisecondsSinceEpoch(event.occurredAtEpochMillis),
  );
  final period = RegExp(r'^\d{4}-W\d{2}$').hasMatch(event.cycleKey)
      ? PeriodType.weekly
      : RegExp(r'^\d{4}-\d{2}$').hasMatch(event.cycleKey)
      ? PeriodType.monthly
      : null;
  if (period == null) return day;
  // v1 did not save a local day for non-daily events. If a time-zone change
  // moved the timestamp outside its saved cycle, retain that cycle's boundary.
  final start = cycleStartDate(period, event.cycleKey);
  final end = cycleEndDate(period, event.cycleKey);
  return day.isBefore(start)
      ? start
      : day.isAfter(end)
      ? end
      : day;
}

Habit changeArchiveStatus(Habit habit, bool archived, DateTime now) {
  if (habit.isArchived == archived) return habit;
  final day = dateKeyLocal(now);
  final ranges = [...habit.pausedPeriods];
  if (archived) {
    ranges.add(HabitPause(day));
  } else {
    // An older database/backup may only know the current archive timestamp.
    final start = ranges.isNotEmpty && ranges.last.end == null
        ? ranges.removeLast().start
        : dateKeyLocal(DateTime.fromMillisecondsSinceEpoch(habit.archivedAt!));
    if (start.compareTo(day) < 0) ranges.add(HabitPause(start, day));
  }
  return habit.copyWith(
    archivedAt: archived ? now.millisecondsSinceEpoch : null,
    pausedPeriods: ranges,
    updatedAt: now.millisecondsSinceEpoch,
  );
}

bool intersectsHabitPause(Habit habit, DateTime first, DateTime last) {
  if (habit.pausedPeriods.isEmpty) return false;
  final start = dateKeyLocal(first);
  final end = dateKeyLocal(last);
  return habit.pausedPeriods.any(
    (pause) =>
        pause.start.compareTo(end) <= 0 &&
        (pause.end == null || pause.end!.compareTo(start) > 0),
  );
}

DateTime? archiveLocalDay(Habit habit) {
  if (habit.archivedAt == null) return null;
  if (habit.pausedPeriods.isNotEmpty && habit.pausedPeriods.last.end == null) {
    return DateTime.parse(habit.pausedPeriods.last.start);
  }
  return dateOnly(DateTime.fromMillisecondsSinceEpoch(habit.archivedAt!));
}

bool isHabitScheduledOn(Habit habit, DateTime localDay) {
  final day = dateOnly(localDay);
  final created = dateOnly(
    DateTime.fromMillisecondsSinceEpoch(habit.createdAt),
  );
  if (day.isBefore(created)) return false;
  final archived = archiveLocalDay(habit);
  if ((archived != null && day.isAfter(archived)) ||
      intersectsHabitPause(habit, day, day)) {
    return false;
  }
  return habit.period != PeriodType.daily ||
      habit.weekdays.contains(day.weekday);
}

void validateHabit(Habit habit) {
  if (habit.name.trim().isEmpty || habit.name.trim().length > 40) {
    throw ArgumentError('习惯名称需要 1 到 40 个字');
  }
  if (habit.target < 1 || habit.target > 999) {
    throw ArgumentError('次数必须在 1 到 999 之间');
  }
  if (habit.weekdays.isEmpty ||
      habit.weekdays.any((day) => day < 1 || day > 7) ||
      habit.weekdays.toSet().length != habit.weekdays.length) {
    throw ArgumentError('至少选择一个有效星期，且不能重复');
  }
  if (habit.thresholdMode == ThresholdMode.fixed &&
      (habit.fixedThreshold == null ||
          habit.fixedThreshold! < 1 ||
          habit.fixedThreshold! > habit.target)) {
    throw ArgumentError('临界阈值必须在额度范围内');
  }
}

void validateRecordDay(Habit habit, DateTime localDay, DateTime localNow) {
  if (dateOnly(localDay).isAfter(dateOnly(localNow))) {
    throw ArgumentError('不能记录未来的日期');
  }
  if (habit.isArchived) throw StateError('请先恢复这个习惯，再添加记录');
  if (intersectsHabitPause(habit, localDay, localDay)) {
    throw ArgumentError('该日期处于习惯归档期间');
  }
  if (!isHabitScheduledOn(habit, localDay)) {
    throw ArgumentError('该日期早于创建日期或不是计划日');
  }
}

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

String eventDayKey(HabitEvent e) =>
    e.localDate ?? dateKeyLocal(eventLocalDate(e));

/// One snapshot of the ledger, shared by the calendar and report tabs.
class EventHistory {
  EventHistory(this.rows);
  final List<HabitEvent> rows;
  late final _counts = _countCycles();
  late final _days = _groupDays();

  Map<(int, String), int> _countCycles() {
    final counts = <(int, String), int>{};
    for (final e in rows) {
      final key = (e.habitId, e.cycleKey);
      counts[key] = (counts[key] ?? 0) + 1;
    }
    return counts;
  }

  Map<String, List<HabitEvent>> _groupDays() {
    final days = <String, List<HabitEvent>>{};
    for (final e in rows) {
      (days[eventDayKey(e)] ??= []).add(e);
    }
    return days;
  }

  int count(Habit habit, DateTime date) =>
      _counts[(habit.id, cycleKeyFor(habit.period, date))] ?? 0;

  List<HabitEvent> onDay(DateTime day) => _days[dateKeyLocal(day)] ?? const [];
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
  HabitEvent? latest;
  for (final e in events) {
    if (e.habitId != habitId || e.cycleKey != cycleKey) continue;
    if (latest == null ||
        e.occurredAtEpochMillis > latest.occurredAtEpochMillis ||
        e.occurredAtEpochMillis == latest.occurredAtEpochMillis &&
            (e.id ?? 0) > (latest.id ?? 0)) {
      latest = e;
    }
  }
  return latest;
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
