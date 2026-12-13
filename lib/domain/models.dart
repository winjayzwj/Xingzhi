enum HabitType { goal, quota }

enum PeriodType { daily, weekly, monthly, once }

enum ThresholdMode { auto, fixed }

enum XingzhiThemePreference { system, light, dark }

enum PandaPalette {
  white,
  sky,
  sunrise,
  rose,
  apricot;

  static PandaPalette fromName(Object? name) =>
      values.firstWhere((palette) => palette.name == name, orElse: () => white);
}

enum AppTab { home, selfDiscipline, stats, profile, focus }

enum PermissionCapability { available, degraded, unavailable }

/// Local calendar dates. The first day is paused and the end day is active.
class HabitPause {
  const HabitPause(this.start, [this.end]);
  final String start;
  final String? end;

  Map<String, String?> toJson() => {'start': start, 'end': end};
}

class Habit {
  const Habit({
    this.id,
    required this.name,
    required this.type,
    required this.period,
    required this.target,
    this.colorToken = 'blue',
    this.iconId,
    this.thresholdMode = ThresholdMode.auto,
    this.fixedThreshold,
    this.lastWarnedCycleKey,
    this.weekdays = const [1, 2, 3, 4, 5, 6, 7],
    this.archivedAt,
    this.pausedPeriods = const [],
    this.sortOrder = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final String name;
  final HabitType type;
  final PeriodType period;
  final int target;
  final String colorToken;
  final String? iconId;
  final ThresholdMode thresholdMode;
  final int? fixedThreshold;
  final String? lastWarnedCycleKey;
  final List<int> weekdays;
  final int? archivedAt;
  final List<HabitPause> pausedPeriods;
  final int sortOrder;
  final int createdAt;
  final int updatedAt;

  int get effectiveTarget => target < 1 ? 1 : target;
  bool get isArchived => archivedAt != null;

  Habit copyWith({
    int? id,
    String? name,
    HabitType? type,
    PeriodType? period,
    int? target,
    String? colorToken,
    Object? iconId = _unchanged,
    ThresholdMode? thresholdMode,
    Object? fixedThreshold = _unchanged,
    Object? lastWarnedCycleKey = _unchanged,
    List<int>? weekdays,
    Object? archivedAt = _unchanged,
    List<HabitPause>? pausedPeriods,
    int? sortOrder,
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
      iconId: identical(iconId, _unchanged) ? this.iconId : iconId as String?,
      thresholdMode: thresholdMode ?? this.thresholdMode,
      fixedThreshold: identical(fixedThreshold, _unchanged)
          ? this.fixedThreshold
          : fixedThreshold as int?,
      lastWarnedCycleKey: identical(lastWarnedCycleKey, _unchanged)
          ? this.lastWarnedCycleKey
          : lastWarnedCycleKey as String?,
      weekdays: weekdays ?? this.weekdays,
      archivedAt: identical(archivedAt, _unchanged)
          ? this.archivedAt
          : archivedAt as int?,
      pausedPeriods: pausedPeriods ?? this.pausedPeriods,
      sortOrder: sortOrder ?? this.sortOrder,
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
    this.note = '',
    this.localDate,
  });

  final int? id;
  final int habitId;
  final int occurredAtEpochMillis;
  final String cycleKey;
  final String note;
  final String? localDate;

  HabitEvent copyWith({
    int? id,
    int? habitId,
    int? occurredAtEpochMillis,
    String? cycleKey,
    String? note,
    String? localDate,
  }) {
    return HabitEvent(
      id: id ?? this.id,
      habitId: habitId ?? this.habitId,
      occurredAtEpochMillis:
          occurredAtEpochMillis ?? this.occurredAtEpochMillis,
      cycleKey: cycleKey ?? this.cycleKey,
      note: note ?? this.note,
      localDate: localDate ?? this.localDate,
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
    this.palette = PandaPalette.white,
    this.lastQuoteShownDate,
    this.selectedTab = AppTab.home,
  });

  final XingzhiThemePreference themeMode;
  final PandaPalette palette;
  final String? lastQuoteShownDate;
  final AppTab selectedTab;

  Preferences copyWith({
    XingzhiThemePreference? themeMode,
    PandaPalette? palette,
    Object? lastQuoteShownDate = _unchanged,
    AppTab? selectedTab,
  }) {
    return Preferences(
      themeMode: themeMode ?? this.themeMode,
      palette: palette ?? this.palette,
      lastQuoteShownDate: identical(lastQuoteShownDate, _unchanged)
          ? this.lastQuoteShownDate
          : lastQuoteShownDate as String?,
      selectedTab: selectedTab ?? this.selectedTab,
    );
  }
}
