import 'cycle.dart';
import 'habit_rules.dart';
import 'models.dart';

const int minutesPerDay = 24 * 60;

bool isValidMinuteOfDay(int minuteOfDay) =>
    minuteOfDay >= 0 && minuteOfDay < minutesPerDay;

List<int> normalizeReminderMinutes(Iterable<int> minutes) {
  final normalized = minutes.where(isValidMinuteOfDay).toSet().toList()..sort();
  return normalized;
}

class ReminderPlanInput {
  const ReminderPlanInput({
    required this.reminder,
    required this.habit,
    this.events = const [],
  });

  final Reminder reminder;
  final Habit habit;
  final List<HabitEvent> events;
}

/// A single occurrence, expressed in device-local calendar time.
class PlannedReminder {
  const PlannedReminder({
    required this.id,
    required this.reminderId,
    required this.habitId,
    required this.scheduledAt,
    required this.title,
    required this.body,
    required this.cycleKey,
  });

  final int id;
  final int reminderId;
  final int habitId;
  final DateTime scheduledAt;
  final String title;
  final String body;
  final String cycleKey;

  String get payload =>
      '$reminderPlanPayloadPrefix$reminderId/$habitId/'
      '${dateKeyLocal(scheduledAt)}/${scheduledAt.hour * 60 + scheduledAt.minute}';
}

const reminderPlanPayloadPrefix = 'xingzhi/reminder/v2/';
const reminderPlanIdBase = 0x40000000;
const reminderPlanIdMask = 0x3fffffff;

/// Keeps the earliest occurrences across all habits, including future cycles
/// after a completed goal. The window includes today and ends before day 30.
/// Calendar construction (rather than adding 24 hours) preserves wall time
/// across daylight-saving transitions. iOS permits at most 64 pending requests.
List<PlannedReminder> buildReminderPlan({
  required List<ReminderPlanInput> inputs,
  required DateTime localNow,
  int days = 30,
  int limit = 64,
}) {
  if (days <= 0 || limit <= 0) return const [];
  final horizon = days > 30 ? 30 : days;
  final capacity = limit > 64 ? 64 : limit;
  final now = DateTime(
    localNow.year,
    localNow.month,
    localNow.day,
    localNow.hour,
    localNow.minute,
    localNow.second,
    localNow.millisecond,
    localNow.microsecond,
  );
  final candidates = <PlannedReminder>[];
  final seen = <String>{};
  for (final input in inputs) {
    final reminder = input.reminder;
    final habit = input.habit;
    if (!reminder.enabled ||
        !isValidMinuteOfDay(reminder.minuteOfDay) ||
        habit.isArchived ||
        (habit.id != null && habit.id != reminder.habitId)) {
      continue;
    }
    // Unsaved reminders have a separate, collision-free logical identity.
    final reminderId =
        reminder.id ??
        -(reminder.habitId * minutesPerDay + reminder.minuteOfDay + 1);
    final created = DateTime.fromMillisecondsSinceEpoch(habit.createdAt);
    for (var offset = 0; offset < horizon; offset++) {
      final scheduled = DateTime(
        now.year,
        now.month,
        now.day + offset,
        reminder.minuteOfDay ~/ 60,
        reminder.minuteOfDay % 60,
      );
      if (!scheduled.isAfter(now) ||
          scheduled.isBefore(created) ||
          !isHabitScheduledOn(habit, scheduled)) {
        continue;
      }
      final key = cycleKeyFor(habit.period, scheduled);
      if (habit.type == HabitType.goal &&
          countForEvents(input.events, reminder.habitId, key) >=
              habit.effectiveTarget) {
        continue;
      }
      final candidate = PlannedReminder(
        id: 0,
        reminderId: reminderId,
        habitId: reminder.habitId,
        scheduledAt: scheduled,
        title: habit.name,
        body: plannedReminderBody(habit),
        cycleKey: key,
      );
      if (seen.add(candidate.payload)) candidates.add(candidate);
    }
  }
  candidates.sort((a, b) {
    final time = a.scheduledAt.compareTo(b.scheduledAt);
    if (time != 0) return time;
    final habit = a.habitId.compareTo(b.habitId);
    if (habit != 0) return habit;
    return a.reminderId.compareTo(b.reminderId);
  });

  // Equal-time reminders take turns by habit, so one habit with many reminder
  // rows cannot consume every slot at that time. Input order never breaks ties.
  final ordered = <PlannedReminder>[];
  for (var start = 0; start < candidates.length && ordered.length < capacity;) {
    var end = start;
    final byHabit = <int, List<PlannedReminder>>{};
    while (end < candidates.length &&
        candidates[end].scheduledAt == candidates[start].scheduledAt) {
      final item = candidates[end++];
      (byHabit[item.habitId] ??= []).add(item);
    }
    final groups = byHabit.values.toList();
    for (var round = 0; ordered.length < capacity; round++) {
      var added = false;
      for (final group in groups) {
        if (round < group.length && ordered.length < capacity) {
          ordered.add(group[round]);
          added = true;
        }
      }
      if (!added) break;
    }
    start = end;
  }

  final usedIds = <int>{};
  return List.unmodifiable([
    for (final item in ordered)
      PlannedReminder(
        id: _uniquePlanId(item.payload, usedIds),
        reminderId: item.reminderId,
        habitId: item.habitId,
        scheduledAt: item.scheduledAt,
        title: item.title,
        body: item.body,
        cycleKey: item.cycleKey,
      ),
  ]);
}

int _uniquePlanId(String identity, Set<int> usedIds) {
  var hash = 0;
  for (final unit in identity.codeUnits) {
    hash = (hash * 31 + unit) & reminderPlanIdMask;
  }
  var id = reminderPlanIdBase | hash;
  while (!usedIds.add(id)) {
    id = reminderPlanIdBase | ((id + 1) & reminderPlanIdMask);
  }
  return id;
}

String plannedReminderBody(Habit habit) {
  final period = switch (habit.period) {
    PeriodType.daily => '今天',
    PeriodType.weekly => '本周',
    PeriodType.monthly => '本月',
    PeriodType.once => '',
  };
  if (habit.type == HabitType.quota) {
    return '留意「${habit.name}」$period的使用额度';
  }
  return period.isEmpty ? '「${habit.name}」尚未完成' : '$period还有「${habit.name}」待完成';
}
