import 'cycle.dart';
import 'habit_rules.dart';
import 'models.dart';

class HabitStreak {
  const HabitStreak({required this.current, required this.longest});

  /// Counts scheduled days, weeks or months according to the habit's period.
  final int current;
  final int longest;
}

class HabitStatSummary {
  const HabitStatSummary({
    required this.habit,
    required this.endedCycleCount,
    required this.metCycleCount,
    required this.recordCount,
    required this.oneTimeCompletedCount,
    this.streak = const HabitStreak(current: 0, longest: 0),
  });

  final Habit habit;
  final int endedCycleCount;
  final int metCycleCount;
  final int recordCount;
  final int oneTimeCompletedCount;
  final HabitStreak streak;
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

/// A single immutable snapshot and local day. Changing the report range only
/// slices its calendar, leaving lifetime streaks and history counts intact.
class StatsIndex {
  StatsIndex({
    required List<Habit> habits,
    required List<HabitEvent> events,
    required DateTime localNow,
  }) : this.fromHistory(
         habits: habits,
         history: EventHistory(events),
         localNow: localNow,
       );

  StatsIndex.fromHistory({
    required List<Habit> habits,
    required this.history,
    required DateTime localNow,
  }) : today = dateOnly(localNow) {
    final grouped = <int, List<HabitEvent>>{};
    for (final event in history.rows) {
      (grouped[event.habitId] ??= []).add(event);
    }
    final first = <PeriodType, DateTime>{};
    for (final habit in habits) {
      final history = _History(habit, grouped[habit.id] ?? const [], today);
      _histories.add(history);
      final prior = first[habit.period];
      if (prior == null || history.created.isBefore(prior)) {
        first[habit.period] = history.created;
      }
    }
    _histories.sort((a, b) {
      final byName = a.habit.name.compareTo(b.habit.name);
      return byName != 0
          ? byName
          : (a.habit.id ?? 0).compareTo(b.habit.id ?? 0);
    });
    first.forEach((period, start) {
      _calendar[period] = calendarCycles(period, start, today).toList();
    });
  }

  final EventHistory history;
  final DateTime today;
  final _histories = <_History>[];
  final _calendar = <PeriodType, List<CalendarCycle>>{};
  late final int currentGoalStreak = _goalStreak();

  int _goalStreak() {
    final daily = _histories
        .where(
          (history) =>
              history.habit.type == HabitType.goal &&
              history.habit.period == PeriodType.daily &&
              !history.habit.isArchived,
        )
        .toList();
    if (daily.isEmpty) return 0;
    var streak = 0;
    for (final day
        in _calendar[PeriodType.daily]?.reversed ?? const <CalendarCycle>[]) {
      var scheduled = false;
      var complete = true;
      for (final history in daily) {
        if (!history.eligible(day)) continue;
        scheduled = true;
        if (!history.met(day)) {
          complete = false;
          break;
        }
      }
      if (!complete && day.first != today) break;
      if (scheduled && complete) streak++;
    }
    return streak;
  }

  List<int> trend({required DateTime startDate, required DateTime endDate}) =>
      _trend(history, dateOnly(startDate), _end(endDate));

  DateTime _end(DateTime date) => date.isAfter(today) ? today : dateOnly(date);

  OverallStats window({
    int windowDays = 7,
    DateTime? startDate,
    DateTime? endDate,
  }) {
    final end = _end(endDate ?? today);
    final start = dateOnly(startDate ?? windowStartFor(end, windowDays));
    final firstKey = dateKeyLocal(start);
    final lastKey = dateKeyLocal(end);
    final ranges = _calendar.map(
      (period, cycles) => MapEntry(
        period,
        cycles
            .where(
              (cycle) =>
                  !cycle.last.isBefore(start) &&
                  !cycle.last.isAfter(end) &&
                  cycle.last.isBefore(today),
            )
            .toList(),
      ),
    );
    final summaries = <HabitStatSummary>[];
    var goalEnded = 0;
    var goalMet = 0;
    var quotaEnded = 0;
    var quotaHeld = 0;
    var oneTimeCompleted = 0;
    var total = 0;
    for (final history in _histories) {
      final habit = history.habit;
      final completed = history.completedOn;
      final once =
          completed != null &&
              completed.compareTo(firstKey) >= 0 &&
              completed.compareTo(lastKey) <= 0
          ? 1
          : 0;
      final records = end.isBefore(start)
          ? 0
          : history.bound(lastKey, inclusive: true) - history.bound(firstKey);
      total += records;
      oneTimeCompleted += once;
      var ended = 0;
      var met = 0;
      for (final cycle in ranges[habit.period]!) {
        if (!history.eligible(cycle)) continue;
        ended++;
        if (history.met(cycle)) met++;
      }
      if (habit.type == HabitType.goal) {
        goalEnded += ended;
        goalMet += met;
      } else {
        quotaEnded += ended;
        quotaHeld += met;
      }
      summaries.add(
        HabitStatSummary(
          habit: habit,
          endedCycleCount: ended,
          metCycleCount: met,
          recordCount: records,
          oneTimeCompletedCount: once,
          streak: history.streak ??= history.lifetime(
            _calendar[habit.period]!,
            today,
          ),
        ),
      );
    }
    return OverallStats(
      goalEndedCycles: goalEnded,
      goalMetCycles: goalMet,
      quotaEndedCycles: quotaEnded,
      quotaHeldCycles: quotaHeld,
      totalRecords: total,
      oneTimeGoalCompletedCount: oneTimeCompleted,
      summaries: summaries,
    );
  }
}

class _History {
  _History(this.habit, List<HabitEvent> events, DateTime today)
    : created = dateOnly(DateTime.fromMillisecondsSinceEpoch(habit.createdAt)),
      archive = archiveLocalDay(habit) {
    final first = dateKeyLocal(created);
    final last = dateKeyLocal(
      archive != null && archive!.isBefore(today) ? archive! : today,
    );
    final once = <String>[];
    var ordered = true;
    for (final event in events) {
      final date = eventDayKey(event);
      if (date.compareTo(first) < 0 || date.compareTo(last) > 0) continue;
      if (ordered && days.isNotEmpty && days.last.compareTo(date) > 0) {
        ordered = false;
      }
      days.add(date);
      if (habit.period == PeriodType.once && event.cycleKey == 'once') {
        once.add(date);
      }
      counts[event.cycleKey] = (counts[event.cycleKey] ?? 0) + 1;
    }
    if (!ordered) days.sort();
    if (habit.period == PeriodType.once &&
        habit.type == HabitType.goal &&
        once.length >= habit.effectiveTarget) {
      if (!ordered && once.length != days.length) once.sort();
      completedOn = (once.length == days.length
          ? days
          : once)[habit.effectiveTarget - 1];
    }
  }

  final Habit habit;
  final DateTime created;
  final DateTime? archive;
  final days = <String>[];
  final counts = <String, int>{};
  String? completedOn;
  HabitStreak? streak;

  // Number of events before the boundary, including equal days for the upper bound.
  int bound(String day, {bool inclusive = false}) {
    var lo = 0;
    var hi = days.length;
    while (lo < hi) {
      final mid = (lo + hi) ~/ 2;
      final cmp = days[mid].compareTo(day);
      if (cmp < 0 || inclusive && cmp == 0) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  bool eligible(CalendarCycle cycle) =>
      !cycle.first.isBefore(created) &&
      (archive == null || cycle.last.isBefore(archive!)) &&
      (habit.period != PeriodType.daily ||
          habit.weekdays.contains(cycle.first.weekday)) &&
      !intersectsHabitPause(habit, cycle.first, cycle.last);

  bool met(CalendarCycle cycle) {
    final count = counts[cycle.key] ?? 0;
    return habit.type == HabitType.goal
        ? count >= habit.effectiveTarget
        : count <= habit.effectiveTarget;
  }

  HabitStreak lifetime(List<CalendarCycle> cycles, DateTime today) {
    var current = 0;
    var longest = 0;
    for (final cycle in cycles) {
      if (cycle.last.isBefore(today)) {
        if (!eligible(cycle)) continue;
        current = met(cycle) ? current + 1 : 0;
      } else {
        // Open cycles may extend a goal streak but never settle a quota.
        if (habit.type != HabitType.goal ||
            habit.isArchived ||
            !met(cycle) ||
            cycle.first.isBefore(created) ||
            !isHabitScheduledOn(habit, today) ||
            intersectsHabitPause(habit, cycle.first, today)) {
          continue;
        }
        current++;
      }
      if (current > longest) longest = current;
    }
    return HabitStreak(current: current, longest: longest);
  }
}

List<int> _trend(EventHistory history, DateTime start, DateTime end) => [
  for (
    var day = start;
    !day.isAfter(end);
    day = DateTime(day.year, day.month, day.day + 1)
  )
    history.onDay(day).length,
];

List<int> dailyRecordTrend(
  List<HabitEvent> events,
  DateTime localNow, {
  int days = 7,
  DateTime? startDate,
  DateTime? endDate,
}) {
  if (days < 1 && startDate == null) return const [];
  final today = dateOnly(localNow);
  var end = dateOnly(endDate ?? today);
  if (end.isAfter(today)) end = today;
  return _trend(
    EventHistory(events),
    dateOnly(startDate ?? windowStartFor(end, days)),
    end,
  );
}

OverallStats computeStats({
  required List<Habit> habits,
  required List<HabitEvent> events,
  required DateTime localNow,
  int windowDays = 7,
  DateTime? startDate,
  DateTime? endDate,
}) => StatsIndex(
  habits: habits,
  events: events,
  localNow: localNow,
).window(windowDays: windowDays, startDate: startDate, endDate: endDate);

int currentGoalStreak({
  required List<Habit> habits,
  required List<HabitEvent> events,
  required DateTime localNow,
}) => StatsIndex(
  habits: habits,
  events: events,
  localNow: localNow,
).currentGoalStreak;

HabitStreak habitStreak({
  required Habit habit,
  required List<HabitEvent> events,
  required DateTime localNow,
}) => computeStats(
  habits: [habit],
  events: events,
  localNow: localNow,
).summaries.single.streak;
