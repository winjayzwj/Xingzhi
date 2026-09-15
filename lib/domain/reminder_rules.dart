class ReminderClockValue {
  const ReminderClockValue({
    required this.isPm,
    required this.hour,
    required this.minute,
  });

  final bool isPm;
  final int hour;
  final int minute;

  @override
  bool operator ==(Object other) {
    return other is ReminderClockValue &&
        other.isPm == isPm &&
        other.hour == hour &&
        other.minute == minute;
  }

  @override
  int get hashCode => Object.hash(isPm, hour, minute);
}

const int minutesPerDay = 24 * 60;

bool isValidMinuteOfDay(int minuteOfDay) =>
    minuteOfDay >= 0 && minuteOfDay < minutesPerDay;

List<int> normalizeReminderMinutes(Iterable<int> minutes) {
  final normalized = minutes.where(isValidMinuteOfDay).toSet().toList()..sort();
  return normalized;
}

int minuteOfDayFrom12Hour({
  required bool isPm,
  required int hour,
  required int minute,
}) {
  if (hour < 1 || hour > 12) {
    throw ArgumentError.value(hour, 'hour', 'must be between 1 and 12');
  }
  if (minute < 0 || minute > 59) {
    throw ArgumentError.value(minute, 'minute', 'must be between 0 and 59');
  }
  final baseHour = hour == 12 ? 0 : hour;
  return (baseHour + (isPm ? 12 : 0)) * 60 + minute;
}

ReminderClockValue splitMinuteOfDay(int minuteOfDay) {
  if (!isValidMinuteOfDay(minuteOfDay)) {
    throw ArgumentError.value(
      minuteOfDay,
      'minuteOfDay',
      'must be between 0 and 1439',
    );
  }
  final hour24 = minuteOfDay ~/ 60;
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  return ReminderClockValue(
    isPm: hour24 >= 12,
    hour: hour12,
    minute: minuteOfDay % 60,
  );
}

String reminderTimeLabel(int minuteOfDay) {
  final value = splitMinuteOfDay(minuteOfDay);
  final period = value.isPm ? '下午' : '上午';
  return '$period ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
}
