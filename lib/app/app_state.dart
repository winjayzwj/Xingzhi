import 'package:flutter/foundation.dart';

import '../core/database/app_database.dart';
import '../core/notifications/notification_service.dart';
import '../domain/cycle.dart';
import '../domain/habit_rules.dart';
import '../domain/models.dart';

class AppState extends ChangeNotifier {
  AppState({AppDatabase? database, NotificationService? notifications})
    : _database = database ?? AppDatabase.instance,
      _notifications = notifications ?? LocalNotificationService();

  final AppDatabase _database;
  final NotificationService _notifications;

  List<Habit> habits = const [];
  List<HabitEvent> events = const [];
  List<Reminder> reminders = const [];
  Preferences preferences = const Preferences();
  PermissionCapability notificationCapability =
      PermissionCapability.unavailable;
  bool isLoading = true;
  String? errorMessage;

  bool get shouldShowQuote =>
      preferences.lastQuoteShownDate != dateKeyLocal(DateTime.now());

  List<HabitCombo> get combos => [
    for (final habit in habits)
      HabitCombo(
        habit: habit,
        reminders: reminders.where((item) => item.habitId == habit.id).toList(),
      ),
  ];

  Future<void> initialize() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      habits = await _database.loadHabits();
      events = await _database.loadEvents();
      reminders = await _database.loadReminders();
      preferences = await _database.loadPreferences();
      notificationCapability = await _notifications.getCapability();
      await syncNotifications();
    } catch (error) {
      errorMessage = '本地数据加载失败，请重试。\n$error';
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> markQuoteShown() async {
    preferences = preferences.copyWith(
      lastQuoteShownDate: dateKeyLocal(DateTime.now()),
    );
    await _database.savePreferences(preferences);
    notifyListeners();
  }

  Future<void> selectTab(AppTab tab) async {
    if (preferences.selectedTab == tab) return;
    preferences = preferences.copyWith(selectedTab: tab);
    await _database.savePreferences(preferences);
    notifyListeners();
  }

  Future<void> setTheme(XingzhiThemePreference themeMode) async {
    preferences = preferences.copyWith(themeMode: themeMode);
    await _database.savePreferences(preferences);
    notifyListeners();
  }

  Future<int> createHabit({
    required Habit habit,
    List<Reminder> newReminders = const [],
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final normalized = habit.copyWith(createdAt: now, updatedAt: now);
    final id = await _database.inTransaction((txn) async {
      final habitId = await _database.insertHabitInTx(txn, normalized);
      for (final reminder in newReminders) {
        await _database.insertReminderInTx(
          txn,
          reminder.copyWith(habitId: habitId, id: null),
        );
      }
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
    final existingReminders = reminders
        .where((item) => item.habitId == habit.id)
        .toList();
    await _cancelReminders(existingReminders);
    final updated = habit.copyWith(
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    await _database.inTransaction((txn) async {
      await _database.updateHabitInTx(txn, updated);
      await _database.deleteRemindersForHabitInTx(txn, habit.id!);
      for (final reminder in newReminders) {
        await _database.insertReminderInTx(
          txn,
          reminder.copyWith(habitId: habit.id, id: null),
        );
      }
    });
    await _reload();
    await syncNotifications();
  }

  Future<void> deleteHabit(Habit habit) async {
    final oldReminders = reminders
        .where((item) => item.habitId == habit.id)
        .toList();
    await _database.deleteHabit(habit.id!);
    await _cancelReminders(oldReminders);
    await _reload();
  }

  Future<bool> record(Habit habit, {DateTime? localNow}) async {
    final now = localNow ?? DateTime.now();
    final state = currentStateFor(habit, events, now);
    if (!allowsRecord(state)) return false;
    final shouldWarn = shouldWarnOnRecord(
      habit: habit,
      events: events,
      cycleKey: state.cycleKey,
    );
    final event = HabitEvent(
      habitId: habit.id!,
      occurredAtEpochMillis: now.millisecondsSinceEpoch,
      cycleKey: state.cycleKey,
    );
    await _database.inTransaction((txn) async {
      await _database.insertEventInTx(txn, event);
      if (shouldWarn) {
        await _database.updateHabitWarnedCycleInTx(
          txn,
          habit.id!,
          state.cycleKey,
        );
      }
    });
    await _reload();
    if (shouldWarn) {
      await _notifications.notifyNow(
        id: habit.id! * 100000 + now.millisecondsSinceEpoch % 100000,
        title: '律己提醒',
        body: '「${habit.name}」已进入临界额度',
      );
    }
    await syncNotifications();
    return true;
  }

  Future<bool> undo(Habit habit, {DateTime? localNow}) async {
    final now = localNow ?? DateTime.now();
    final state = currentStateFor(habit, events, now);
    if (!allowsUndo(state)) return false;
    final latest = latestEventForCycle(events, habit.id!, state.cycleKey);
    if (latest?.id == null) return false;
    await _database.deleteEvent(latest!.id!);
    await _reload();
    await syncNotifications();
    return true;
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
      await _cancelReminders(reminders.where((item) => item.id != null));
      final now = DateTime.now();
      final active = <ActiveReminder>[];
      for (final combo in combos) {
        if (!reminderShouldBeActive(
          habit: combo.habit,
          events: events,
          localNow: now,
        )) {
          continue;
        }
        for (final reminder in combo.reminders.where((item) => item.enabled)) {
          active.add(
            ActiveReminder(reminder: reminder, habitName: combo.habit.name),
          );
        }
      }
      await _notifications.sync(activeReminders: active);
    } on Exception {
      notificationCapability = PermissionCapability.unavailable;
      notifyListeners();
    }
  }

  Future<void> _cancelReminders(Iterable<Reminder> items) async {
    for (final reminder in items) {
      if (reminder.id != null) await _notifications.cancel(reminder.id!);
    }
  }

  Future<void> _reload() async {
    habits = await _database.loadHabits();
    events = await _database.loadEvents();
    reminders = await _database.loadReminders();
    notifyListeners();
  }
}
