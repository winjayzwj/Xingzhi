enum HabitType { goal, quota }

enum PeriodType { daily, weekly, monthly, once }

enum ThresholdMode { auto, fixed }

enum XingzhiThemePreference { system, light, dark }

enum AppTab { home, selfDiscipline, stats, profile }

enum PermissionCapability { available, degraded, unavailable }

class Habit {
  const Habit({
    this.id,
    required this.name,
    required this.type,
    required this.period,
    required this.target,
    this.colorToken = 'blue',
    this.thresholdMode = ThresholdMode.auto,
    this.fixedThreshold,
    this.lastWarnedCycleKey,
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final String name;
  final HabitType type;
  final PeriodType period;
  final int target;
  final String colorToken;
  final ThresholdMode thresholdMode;
  final int? fixedThreshold;
  final String? lastWarnedCycleKey;
  final int createdAt;
  final int updatedAt;

  int get effectiveTarget => target < 1 ? 1 : target;

  Habit copyWith({
    int? id,
    String? name,
    HabitType? type,
    PeriodType? period,
    int? target,
    String? colorToken,
    ThresholdMode? thresholdMode,
    Object? fixedThreshold = _unchanged,
    Object? lastWarnedCycleKey = _unchanged,
    int? createdAt,
    int? updatedAt,
  }) {
    return Habit(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      period: period ?? this.period,
      target: target ?? this.target,
      colorToken: colorToken ?? this.colorToken,
      thresholdMode: thresholdMode ?? this.thresholdMode,
      fixedThreshold: identical(fixedThreshold, _unchanged)
          ? this.fixedThreshold
          : fixedThreshold as int?,
      lastWarnedCycleKey: identical(lastWarnedCycleKey, _unchanged)
          ? this.lastWarnedCycleKey
          : lastWarnedCycleKey as String?,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

const Object _unchanged = Object();

class HabitEvent {
  const HabitEvent({
    this.id,
    required this.habitId,
    required this.occurredAtEpochMillis,
    required this.cycleKey,
  });

  final int? id;
  final int habitId;
  final int occurredAtEpochMillis;
  final String cycleKey;

  HabitEvent copyWith({
    int? id,
    int? habitId,
    int? occurredAtEpochMillis,
    String? cycleKey,
  }) {
    return HabitEvent(
      id: id ?? this.id,
      habitId: habitId ?? this.habitId,
      occurredAtEpochMillis:
          occurredAtEpochMillis ?? this.occurredAtEpochMillis,
      cycleKey: cycleKey ?? this.cycleKey,
    );
  }
}

class Reminder {
  const Reminder({
    this.id,
    required this.habitId,
    required this.minuteOfDay,
    this.enabled = true,
  });

  final int? id;
  final int habitId;
  final int minuteOfDay;
  final bool enabled;

  String get timeLabel {
    final hour = minuteOfDay ~/ 60;
    final minute = minuteOfDay % 60;
    return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
  }

  Reminder copyWith({int? id, int? habitId, int? minuteOfDay, bool? enabled}) {
    return Reminder(
      id: id ?? this.id,
      habitId: habitId ?? this.habitId,
      minuteOfDay: minuteOfDay ?? this.minuteOfDay,
      enabled: enabled ?? this.enabled,
    );
  }
}

class Preferences {
  const Preferences({
    this.themeMode = XingzhiThemePreference.system,
    this.lastQuoteShownDate,
    this.selectedTab = AppTab.home,
  });

  final XingzhiThemePreference themeMode;
  final String? lastQuoteShownDate;
  final AppTab selectedTab;

  Preferences copyWith({
    XingzhiThemePreference? themeMode,
    Object? lastQuoteShownDate = _unchanged,
    AppTab? selectedTab,
  }) {
    return Preferences(
      themeMode: themeMode ?? this.themeMode,
      lastQuoteShownDate: identical(lastQuoteShownDate, _unchanged)
          ? this.lastQuoteShownDate
          : lastQuoteShownDate as String?,
      selectedTab: selectedTab ?? this.selectedTab,
    );
  }
}

/// Cancelled/overflow habits still stay in the list; there is no archive in v1.
class HabitCombo {
  const HabitCombo({required this.habit, required this.reminders});

  final Habit habit;
  final List<Reminder> reminders;
}
