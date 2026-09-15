import 'models.dart';

String _two(int value) => value.toString().padLeft(2, '0');

DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

String dateKeyLocal(DateTime value) {
  final d = dateOnly(value);
  return '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}';
}

String monthKeyLocal(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${_two(value.month)}';

DateTime mondayOfWeek(DateTime value) {
  final day = dateOnly(value);
  final offset = day.weekday - DateTime.monday;
  return day.subtract(Duration(days: offset));
}

/// ISO-8601 week number with Monday as the first day.
String weekKeyLocal(DateTime value) {
  final monday = mondayOfWeek(value);
  final thursday = monday.add(const Duration(days: 3));
  final year = thursday.year;
  final firstMonday = mondayOfWeek(DateTime(year, 1, 4));
  final week = 1 + thursday.difference(firstMonday).inDays ~/ 7;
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
      return mondayOfWeek(DateTime(year, 1, 4))
          .add(Duration(days: (week - 1) * 7));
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
      return start.add(const Duration(days: 6));
    case PeriodType.monthly:
      return DateTime(start.year, start.month + 1, 0);
    case PeriodType.once:
      throw ArgumentError.value(key, 'key', 'once has no end date');
  }
}

bool isCurrentCycle(PeriodType period, String key, DateTime localNow) {
  return cycleKeyFor(period, localNow) == key;
}

DateTime windowStartFor(DateTime localNow, int windowDays) {
  return dateOnly(localNow).subtract(Duration(days: windowDays - 1));
}

DateTime windowEndFor(DateTime localNow) => dateOnly(localNow);

bool eventInWindow(
  int occurredAtEpochMillis,
  DateTime windowStart,
  DateTime windowEnd,
) {
  final day = dateOnly(
    DateTime.fromMillisecondsSinceEpoch(occurredAtEpochMillis),
  );
  return !day.isBefore(windowStart) && !day.isAfter(windowEnd);
}

/// Enumerates cycle starts whose keys can contribute to completion rates.
///
/// Rules:
/// - `once` never appears in this list.
/// - Cycles that started before the habit's creation date are excluded.
/// - A cycle whose end date is after [localNow] is excluded.
/// - The current daily cycle is explicitly excluded because it has not ended yet.
List<String> endedCycleKeysFor({
  required PeriodType period,
  required DateTime createdAtLocal,
  required DateTime localNow,
  required int windowDays,
}) {
  if (period == PeriodType.once) {
    return const [];
  }
  final windowStart = windowStartFor(localNow, windowDays);
  final windowEnd = windowEndFor(localNow);
  final created = dateOnly(createdAtLocal);
  final currentKey = cycleKeyFor(period, localNow);
  final keys = <String>[];

  DateTime firstStart;
  switch (period) {
    case PeriodType.daily:
      firstStart = windowStart.isAfter(created) ? windowStart : created;
      for (
        var day = firstStart;
        !day.isAfter(windowEnd);
        day = day.add(const Duration(days: 1))
      ) {
        final key = cycleKeyFor(period, day);
        if (key == currentKey) {
          continue;
        }
        final end = cycleEndDate(period, key);
        if (end.isAfter(windowEnd)) {
          continue;
        }
        keys.add(key);
      }
      break;
    case PeriodType.weekly:
      var monday = mondayOfWeek(
        windowStart.isAfter(created) ? windowStart : created,
      );
      while (!monday.isAfter(windowEnd)) {
        final key = cycleKeyFor(period, monday);
        if (key != currentKey) {
          final end = cycleEndDate(period, key);
          if (!end.isBefore(windowStart) && !end.isAfter(windowEnd)) {
            keys.add(key);
          }
        }
        monday = monday.add(const Duration(days: 7));
      }
      break;
    case PeriodType.monthly:
      var monthStart = DateTime(windowStart.year, windowStart.month);
      if (monthStart.isBefore(created)) {
        monthStart = DateTime(created.year, created.month);
      }
      while (!monthStart.isAfter(windowEnd)) {
        final key = cycleKeyFor(period, monthStart);
        if (key != currentKey) {
          final end = cycleEndDate(period, key);
          if (!end.isBefore(windowStart) && !end.isAfter(windowEnd)) {
            keys.add(key);
          }
        }
        monthStart = DateTime(monthStart.year, monthStart.month + 1);
      }
      break;
    case PeriodType.once:
      break;
  }
  return keys;
}
