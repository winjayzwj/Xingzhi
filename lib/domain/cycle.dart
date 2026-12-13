import 'models.dart';

String _two(int value) => value.toString().padLeft(2, '0');

DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

String dateKeyLocal(DateTime value) =>
    '${monthKeyLocal(value)}-${_two(value.day)}';

String monthKeyLocal(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${_two(value.month)}';

DateTime mondayOfWeek(DateTime value) {
  final day = dateOnly(value);
  final offset = day.weekday - DateTime.monday;
  return DateTime(day.year, day.month, day.day - offset);
}

/// ISO-8601 week number with Monday as the first day.
String weekKeyLocal(DateTime value) {
  final monday = mondayOfWeek(value);
  final thursday = DateTime(monday.year, monday.month, monday.day + 3);
  final year = thursday.year;
  final firstMonday = mondayOfWeek(DateTime(year, 1, 4));
  final week =
      1 +
      DateTime.utc(thursday.year, thursday.month, thursday.day)
              .difference(
                DateTime.utc(
                  firstMonday.year,
                  firstMonday.month,
                  firstMonday.day,
                ),
              )
              .inDays ~/
          7;
  return '$year-W${_two(week)}';
}

String cycleKeyFor(PeriodType period, DateTime localNow) {
  switch (period) {
    case PeriodType.daily:
      return dateKeyLocal(localNow);
    case PeriodType.weekly:
      return weekKeyLocal(localNow);
    case PeriodType.monthly:
      return monthKeyLocal(localNow);
    case PeriodType.once:
      return 'once';
  }
}

DateTime cycleStartDate(PeriodType period, String key) {
  switch (period) {
    case PeriodType.daily:
      return DateTime.parse(key);
    case PeriodType.monthly:
      return DateTime.parse('$key-01');
    case PeriodType.weekly:
      final match = RegExp(r'^(\d{4})-W(\d{2})$').firstMatch(key);
      if (match == null) {
        throw FormatException('Invalid weekly cycle key: $key');
      }
      final year = int.parse(match.group(1)!);
      final week = int.parse(match.group(2)!);
      final monday = mondayOfWeek(DateTime(year, 1, 4));
      return DateTime(monday.year, monday.month, monday.day + (week - 1) * 7);
    case PeriodType.once:
      throw ArgumentError.value(key, 'key', 'once has no start date');
  }
}

DateTime cycleEndDate(PeriodType period, String key) {
  final start = cycleStartDate(period, key);
  switch (period) {
    case PeriodType.daily:
      return start;
    case PeriodType.weekly:
      return DateTime(start.year, start.month, start.day + 6);
    case PeriodType.monthly:
      return DateTime(start.year, start.month + 1, 0);
    case PeriodType.once:
      throw ArgumentError.value(key, 'key', 'once has no end date');
  }
}

DateTime windowStartFor(DateTime localNow, int windowDays) {
  return DateTime(localNow.year, localNow.month, localNow.day - windowDays + 1);
}

/// Calendar boundaries are shared by every habit of the same period.
typedef CalendarCycle = ({String key, DateTime first, DateTime last});

Iterable<CalendarCycle> calendarCycles(
  PeriodType period,
  DateTime start,
  DateTime end,
) sync* {
  if (period == PeriodType.once) return;
  var first = switch (period) {
    PeriodType.weekly => mondayOfWeek(start),
    PeriodType.monthly => DateTime(start.year, start.month),
    _ => dateOnly(start),
  };
  while (!first.isAfter(end)) {
    final last = switch (period) {
      PeriodType.weekly => DateTime(first.year, first.month, first.day + 6),
      PeriodType.monthly => DateTime(first.year, first.month + 1, 0),
      _ => first,
    };
    yield (key: cycleKeyFor(period, first), first: first, last: last);
    first = DateTime(last.year, last.month, last.day + 1);
  }
}

/// Cycles must be complete and end inside the window, before today and archive.
List<String> endedCycleKeysFor({
  required PeriodType period,
  required DateTime createdAtLocal,
  required DateTime localNow,
  int windowDays = 7,
  DateTime? startDate,
  DateTime? endDate,
  DateTime? archivedAtLocal,
}) {
  final today = dateOnly(localNow);
  var end = dateOnly(endDate ?? today);
  if (end.isAfter(today)) end = today;
  final start = dateOnly(startDate ?? windowStartFor(end, windowDays));
  final created = dateOnly(createdAtLocal);
  final archive = archivedAtLocal == null ? null : dateOnly(archivedAtLocal);
  return [
    for (final cycle in calendarCycles(
      period,
      start.isAfter(created) ? start : created,
      end,
    ))
      if (!cycle.first.isBefore(created) &&
          !cycle.last.isAfter(end) &&
          cycle.last.isBefore(today) &&
          (archive == null || cycle.last.isBefore(archive)))
        cycle.key,
  ];
}
