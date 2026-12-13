import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart' show Transaction;

import '../core/database/app_database.dart';
import '../core/notifications/notification_service.dart';
import '../domain/cycle.dart';
import '../domain/habit_rules.dart';
import '../domain/models.dart';
import '../domain/backup_rules.dart';
import '../domain/reminder_rules.dart';

class AppState extends ChangeNotifier {
  AppState({AppDatabase? database, NotificationService? notifications})
    : _database = database ?? AppDatabase.instance,
      _notifications = notifications ?? LocalNotificationService();

  final AppDatabase _database;
  final NotificationService _notifications;
  final _recordingHabitIds = <int>{};

  bool isRecording(Habit habit) => _recordingHabitIds.contains(habit.id);

  List<Habit> habits = const [];
  EventHistory _history = EventHistory(const []);
  EventHistory get history => _history;
  List<HabitEvent> get events => _history.rows;
  set events(List<HabitEvent> rows) => _history = EventHistory(rows);
  List<Reminder> reminders = const [];
  PlannerRow planner = readPlanner(null);
  Preferences preferences = const Preferences();
  Preferences _saved = const Preferences();
  Completer<void>? _restoring;
  PermissionCapability notificationCapability =
      PermissionCapability.unavailable;
  bool isLoading = true;
  String? errorMessage;

  List<Habit> get activeHabits =>
      habits.where((habit) => !habit.isArchived).toList();

  HabitBackup get backup => HabitBackup(
    habits: habits,
    events: events,
    reminders: reminders,
    preferences: preferences,
    planner: planner,
    exportedAt: DateTime.now().millisecondsSinceEpoch,
  );

  bool get shouldShowQuote =>
      preferences.lastQuoteShownDate != dateKeyLocal(DateTime.now());

  Future<void> initialize() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      habits = await _database.loadHabits();
      await _readEvents();
      reminders = await _database.loadReminders();
      preferences = _saved = await _database.loadPreferences();
      planner = await _database.loadPlanner();
      await refreshNotifications();
    } catch (error) {
      errorMessage = '本地数据加载失败，请重试。\n$error';
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> markQuoteShown() => _savePreferences(
    (p) => p.copyWith(lastQuoteShownDate: dateKeyLocal(DateTime.now())),
  );

  Future<void> selectTab(AppTab tab) =>
      _savePreferences((p) => p.copyWith(selectedTab: tab));

  Future<void> setTheme(XingzhiThemePreference themeMode) =>
      _savePreferences((p) => p.copyWith(themeMode: themeMode));

  Future<void> setPalette(PandaPalette value) =>
      _savePreferences((p) => p.copyWith(palette: value));

  Future<void> _savePreferences(Preferences Function(Preferences) edit) async {
    while (_restoring != null) {
      await _restoring!.future;
    }
    final previous = preferences;
    final next = edit(previous);
    if (next.selectedTab == previous.selectedTab &&
        next.themeMode == previous.themeMode &&
        next.palette == previous.palette &&
        next.lastQuoteShownDate == previous.lastQuoteShownDate) {
      return;
    }
    preferences = next;
    final saved = _database.savePreferences(next);
    notifyListeners();
    try {
      await saved;
      _saved = next;
    } catch (_) {
      // A failed write may also make the database temporarily unreadable.
      if (identical(preferences, next)) {
        preferences = _saved.copyWith(selectedTab: next.selectedTab);
        notifyListeners();
      }
      rethrow;
    }
  }

  Future<int> createHabit({
    required Habit habit,
    List<Reminder> newReminders = const [],
  }) async {
    validateHabit(habit);
    _validateReminders(newReminders);
    final now = DateTime.now().millisecondsSinceEpoch;
    final nextOrder =
        habits.fold<int>(
          -1,
          (value, item) => item.sortOrder > value ? item.sortOrder : value,
        ) +
        1;
    final normalized = habit.copyWith(
      name: habit.name.trim(),
      createdAt: now,
      updatedAt: now,
      sortOrder: nextOrder,
    );
    final id = await _database.inTransaction((txn) async {
      final habitId = await _database.insertHabitInTx(txn, normalized);
      await _insertReminders(txn, habitId, newReminders);
      return habitId;
    });
    await _reload();
    await syncNotifications();
    return id;
  }

  Future<void> updateHabit({
    required Habit habit,
    List<Reminder> newReminders = const [],
  }) async {
    validateHabit(habit);
    _validateReminders(newReminders);
    final updated = habit.copyWith(
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    await _database.inTransaction((txn) async {
      final current = await _database.loadHabit(habit.id!, executor: txn);
      if (current == null) throw StateError('习惯已经删除');
      if (current.type == HabitType.goal &&
          currentStateFor(
            current,
            await _database.loadEventsForHabit(current.id!, executor: txn),
            DateTime.now(),
          ).completed) {
        throw StateError('已完成的目标不能编辑，请先撤销完成');
      }
      await _database.updateHabitInTx(
        txn,
        updated.copyWith(
          name: updated.name.trim(),
          createdAt: current.createdAt,
          archivedAt: current.archivedAt,
          pausedPeriods: current.pausedPeriods,
          sortOrder: current.sortOrder,
          lastWarnedCycleKey: current.lastWarnedCycleKey,
        ),
      );
      await _database.deleteRemindersForHabitInTx(txn, habit.id!);
      await _insertReminders(txn, habit.id!, newReminders);
    });
    await _reload();
    await syncNotifications();
  }

  Future<void> deleteHabit(Habit habit) async {
    await _database.deleteHabit(habit.id!);
    planner = await _database.loadPlanner();
    await _reload(includeEvents: true);
    await syncNotifications();
  }

  Future<bool> record(Habit habit, {DateTime? localNow}) async {
    final now = localNow ?? DateTime.now();
    return _recordAt(habit, now);
  }

  Future<bool> recordForDate(
    Habit habit,
    DateTime localDay, {
    String note = '',
  }) async {
    final now = DateTime.now();
    final day = dateOnly(localDay);
    final time = day == dateOnly(now)
        ? now
        : DateTime(day.year, day.month, day.day, 12);
    return _recordAt(habit, time, note: note, warn: day == dateOnly(now));
  }

  Future<(HabitEvent?, Habit?)> _insertRecord(
    Transaction txn,
    int habitId,
    DateTime occurrence,
    DateTime now, {
    String note = '',
    bool warn = false,
    bool automatic = false,
  }) async {
    final current = await _database.loadHabit(habitId, executor: txn);
    if (automatic &&
        (current == null ||
            current.type != HabitType.goal ||
            current.isArchived ||
            !isHabitScheduledOn(current, occurrence))) {
      return (null, null);
    }
    if (current == null) throw StateError('习惯已经删除');
    validateRecordDay(current, occurrence, now);
    final storedEvents = await _database.loadEventsForHabit(
      current.id!,
      executor: txn,
      cycleKey: cycleKeyFor(current.period, occurrence),
    );
    final cycle = currentStateFor(current, storedEvents, occurrence);
    if (!allowsRecord(cycle)) return (null, null);
    final shouldWarn =
        warn &&
        cycle.cycleKey == cycleKeyFor(current.period, now) &&
        shouldWarnOnRecord(
          habit: current,
          events: storedEvents,
          cycleKey: cycle.cycleKey,
        );
    final event = HabitEvent(
      habitId: current.id!,
      occurredAtEpochMillis: occurrence.millisecondsSinceEpoch,
      cycleKey: cycle.cycleKey,
      localDate: dateKeyLocal(occurrence),
      note: note.trim(),
    );
    final id = await _database.insertEventInTx(txn, event);
    if (shouldWarn) {
      await _database.updateHabitWarnedCycleInTx(
        txn,
        current.id!,
        cycle.cycleKey,
      );
    }

    return (event.copyWith(id: id), shouldWarn ? current : null);
  }

  Future<bool> _recordAt(
    Habit habit,
    DateTime occurrence, {
    String note = '',
    bool warn = true,
  }) async {
    _validateNote(note);
    if (habit.id == null) throw ArgumentError('请先保存习惯');
    if (!_recordingHabitIds.add(habit.id!)) return false;
    notifyListeners();
    try {
      final now = DateTime.now();
      final before = events;
      final (recorded, recordedHabit) = await _database.inTransaction(
        (txn) => _insertRecord(
          txn,
          habit.id!,
          occurrence,
          now,
          note: note,
          warn: warn,
        ),
      );
      if (recorded == null) return false;
      if (recordedHabit != null) habits = await _database.loadHabits();
      await _append(before, recorded);
      if (recordedHabit != null) {
        try {
          await _notifications.notifyNow(
            id: habit.id! * 100000 + now.millisecondsSinceEpoch % 100000,
            title: '律己提醒',
            body: '「${recordedHabit.name}」已进入临界额度',
          );
        } on Exception {
          notificationCapability = PermissionCapability.unavailable;
        }
      }
      await syncNotifications();
      return true;
    } finally {
      _recordingHabitIds.remove(habit.id!);
      notifyListeners();
    }
  }

  // Only publish committed rows. Replace the list so older backups, statistics
  // and widgets retain their snapshot. A competing commit invalidates indices.
  Future<void> _append(List<HabitEvent> before, HabitEvent row) async {
    if (!identical(before, events) ||
        before.isNotEmpty && before.last.id! >= row.id!) {
      await _readEvents();
    } else {
      events = [...before, row];
    }
    notifyListeners();
  }

  // Coalesce concurrent refreshes. A commit during a query invalidates the
  // result, but readers must never invalidate each other's published snapshot.
  Future<void>? _reading;
  bool _readAgain = false;

  Future<void> _readEvents() {
    _readAgain = true;
    return _reading ??= _refreshEvents();
  }

  Future<void> _refreshEvents() async {
    try {
      while (true) {
        _readAgain = false;
        final before = events;
        final snapshot = await _database.loadEvents();
        if (!_readAgain && identical(before, events)) {
          events = snapshot;
          return;
        }
      }
    } finally {
      _reading = null;
    }
  }

  Future<bool> undo(Habit habit, {DateTime? localNow}) async {
    final key = cycleKeyFor(habit.period, localNow ?? DateTime.now());
    final latest = latestEventForCycle(events, habit.id!, key);
    return latest != null && await _changeEvent(latest);
  }

  Future<bool> _changeEvent(HabitEvent event, {String? note}) async {
    final before = events;
    final index = before.lastIndexWhere(
      (e) => e.id == event.id && e.habitId == event.habitId,
    );
    if (index < 0 || event.id == null) return false;
    final changed = note == null
        ? await _database.deleteEvent(event.id!)
        : await _database.updateEventNote(event.id!, note);
    if (!changed) return false;
    if (!identical(before, events)) {
      await _readEvents();
    } else if (note == null) {
      events = before.toList()..removeAt(index);
    } else {
      events = before.toList(growable: false)
        ..[index] = before[index].copyWith(note: note);
    }
    notifyListeners();
    if (note == null) await syncNotifications();
    return true;
  }

  Future<void> updateEventNote(HabitEvent event, String note) async {
    _validateNote(note);
    if (!await _changeEvent(event, note: note.trim())) {
      throw StateError('这条记录已经删除');
    }
  }

  Future<void> deleteHistoryEvent(HabitEvent event) async {
    if (!await _changeEvent(event)) throw StateError('这条记录已经删除');
  }

  Future<void> setArchived(Habit habit, bool archived) async {
    await _database.inTransaction((txn) async {
      final current = await _database.loadHabit(habit.id!, executor: txn);
      if (current == null) throw StateError('习惯已经删除');
      await _database.updateHabitInTx(
        txn,
        changeArchiveStatus(current, archived, DateTime.now()),
      );
    });
    await _reload();
    await syncNotifications();
  }

  Future<void> reorderHabits(List<int> ids) async {
    final activeIds = activeHabits.map((habit) => habit.id!).toSet();
    if (ids.length != activeIds.length ||
        ids.toSet().length != ids.length ||
        !ids.toSet().containsAll(activeIds)) {
      throw ArgumentError('排序列表必须包含所有进行中的习惯');
    }
    await _database.reorderHabits([
      ...ids,
      ...habits.where((habit) => habit.isArchived).map((habit) => habit.id!),
    ]);
    await _reload();
  }

  Future<void> restoreBackup(
    HabitBackup snapshot, {
    bool restorePreferences = false,
  }) async {
    final validated = await compute(validateBackup, snapshot);
    if (restorePreferences) {
      // A tab change writes the entire preferences row. Base it on the
      // committed import, even while the event history is still reloading.
      while (_restoring != null) {
        await _restoring!.future;
      }
      _restoring = Completer<void>();
      try {
        await _database.importBackup(validated, restorePreferences: true);
        preferences = _saved = validated.preferences.copyWith(
          lastQuoteShownDate: _saved.lastQuoteShownDate,
        );
      } finally {
        _restoring!.complete();
        _restoring = null;
      }
    } else {
      await _database.importBackup(validated);
    }
    planner = await _database.loadPlanner();
    await _reload(includeEvents: true);
    await syncNotifications();
    notifyListeners();
  }

  Future<void> refreshNotifications() async {
    notificationCapability = await _notifications.getCapability();
    final end = planner['timer']?['endsAt'] as int?;
    if (end != null && end <= DateTime.now().millisecondsSinceEpoch) {
      await updatePlanner({'op': 'settle', 'id': planner['timer']['id']});
    } else {
      await syncNotifications();
      notifyListeners();
    }
  }

  // Read and consume the active round in the same transaction as its event.
  // A crash or racing foreground callback can never leave just one committed.
  Future<void> updatePlanner(PlannerRow request, {DateTime? localNow}) async {
    final before = events;
    final (next, inserted) = await _database.inTransaction((txn) async {
      final now = localNow ?? DateTime.now();
      final data = await _database.loadPlanner(executor: txn);
      final record = applyPlanner(data, request, now.millisecondsSinceEpoch);
      final timer = data['timer'];
      if (request['op'] == 'start' && timer?['habitId'] != null) {
        final habit = await _database.loadHabit(
          timer['habitId'],
          executor: txn,
        );
        if (habit == null || habit.isArchived || habit.type != HabitType.goal) {
          throw StateError('请选择进行中的目标');
        }
      }
      HabitEvent? inserted;
      if (record != null) {
        final occurrence = DateTime.fromMillisecondsSinceEpoch(
          record['occurredAtEpochMillis'],
        );
        final result = await _insertRecord(
          txn,
          record['id'],
          occurrence,
          now,
          automatic: true,
        );
        inserted = result.$1;
        data['sessions'].last['recorded'] = inserted != null;
      }
      await _database.savePlanner(txn, data);
      return (data, inserted);
    });
    planner = next;
    if (inserted != null) {
      await _append(before, inserted);
    } else {
      notifyListeners();
    }
    await syncNotifications();
  }

  void _validateNote(String note) {
    if (note.length > 500) throw ArgumentError('备注不能超过 500 个字');
  }

  void _validateReminders(List<Reminder> items) {
    if (normalizeReminderMinutes(items.map((item) => item.minuteOfDay))
            .length !=
        items.length) {
      throw ArgumentError('提醒时间无效或重复');
    }
  }

  Future<void> _insertReminders(
    Transaction txn,
    int habitId,
    List<Reminder> items,
  ) async {
    for (final reminder in items) {
      await _database.insertReminderInTx(
        txn,
        reminder.copyWith(habitId: habitId, id: null),
      );
    }
  }

  Future<PermissionCapability> requestNotificationPermission() async {
    notificationCapability = await _notifications.requestPermission();
    notifyListeners();
    if (notificationCapability != PermissionCapability.unavailable) {
      await syncNotifications();
    }
    return notificationCapability;
  }

  Future<void> syncNotifications() async {
    try {
      final enabled = reminders.where((reminder) => reminder.enabled).toList();
      final habitById = {for (final habit in activeHabits) habit.id: habit};
      final eventsByHabit = <int, List<HabitEvent>>{
        for (final reminder in enabled)
          if (habitById.containsKey(reminder.habitId)) reminder.habitId: [],
      };
      if (eventsByHabit.isNotEmpty) {
        for (final event in events) {
          eventsByHabit[event.habitId]?.add(event);
        }
      }
      final active = [
        for (final reminder in enabled)
          if (habitById[reminder.habitId] case final habit?)
            ActiveReminder(
              reminder: reminder,
              habit: habit,
              events: eventsByHabit[reminder.habitId] ?? const [],
            ),
      ];
      await _notifications.sync(activeReminders: active, planner: planner);
    } on Exception {
      notificationCapability = PermissionCapability.unavailable;
      notifyListeners();
    }
  }

  Future<void> _reload({bool includeEvents = false}) async {
    habits = await _database.loadHabits();
    if (includeEvents) await _readEvents();
    reminders = await _database.loadReminders();
    notifyListeners();
  }
}
