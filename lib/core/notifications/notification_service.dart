import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../domain/models.dart';

class ActiveReminder {
  const ActiveReminder({required this.reminder, required this.habitName});

  final Reminder reminder;
  final String habitName;
}

abstract interface class NotificationService {
  Future<PermissionCapability> requestPermission();

  Future<PermissionCapability> getCapability();

  Future<void> sync({required List<ActiveReminder> activeReminders});

  Future<void> cancel(int reminderId);

  Future<void> notifyNow({
    required int id,
    required String title,
    required String body,
  });
}

class LocalNotificationService implements NotificationService {
  LocalNotificationService() {
    _plugin = FlutterLocalNotificationsPlugin();
  }

  late final FlutterLocalNotificationsPlugin _plugin;
  static const _systemChannel = MethodChannel('xingzhi/system');
  static const _androidDetails = AndroidNotificationDetails(
    'habit_reminders',
    '习惯提醒',
    channelDescription: '行止习惯提醒与律己阈值预警',
    importance: Importance.high,
    priority: Priority.high,
  );
  static const _darwinDetails = DarwinNotificationDetails(
    presentAlert: true,
    presentBadge: true,
    presentSound: true,
  );

  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );
    await _plugin.initialize(settings: settings);
    _initialized = true;
  }

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  bool get _isIOS => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  @override
  Future<PermissionCapability> requestPermission() async {
    try {
      if (_isAndroid || _isIOS) await initialize();
      if (_isAndroid) {
        final android = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        final granted = await android?.requestNotificationsPermission();
        await _systemChannel.invokeMethod<bool>('requestExactAlarm');
        if (granted != true) return PermissionCapability.unavailable;
        return PermissionCapability.available;
      }
      if (_isIOS) {
        final ios = _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >();
        final granted = await ios?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        if (granted != true) return PermissionCapability.unavailable;
        return PermissionCapability.available;
      }
      return PermissionCapability.unavailable;
    } on Exception {
      return PermissionCapability.unavailable;
    }
  }

  @override
  Future<PermissionCapability> getCapability() async {
    try {
      if (_isAndroid || _isIOS) await initialize();
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final androidEnabled = android == null
          ? null
          : await android.areNotificationsEnabled();
      var iosEnabled = false;
      if (_isIOS) {
        final ios = _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >();
        final settings = await ios?.checkPermissions();
        iosEnabled = settings?.isEnabled ?? false;
      }
      if (androidEnabled == true || iosEnabled) {
        return PermissionCapability.available;
      }
      return PermissionCapability.unavailable;
    } on Exception {
      return PermissionCapability.unavailable;
    }
  }

  @override
  Future<void> sync({required List<ActiveReminder> activeReminders}) async {
    if (!_isAndroid && !_isIOS) return;
    await initialize();
    if (await getCapability() == PermissionCapability.unavailable) return;
    final canExact = await _canScheduleExactAlarms();
    for (final active in activeReminders) {
      final reminder = active.reminder;
      await _scheduleOne(
        reminderId:
            reminder.id ?? reminder.habitId * 1000 + reminder.minuteOfDay,
        minuteOfDay: reminder.minuteOfDay,
        title: active.habitName,
        body: reminderBody(active.habitName),
        canExact: canExact,
      );
    }
  }

  @override
  Future<void> cancel(int reminderId) async {
    if (_isAndroid || _isIOS) {
      await _plugin.cancel(id: reminderId);
    }
  }

  @override
  Future<void> notifyNow({
    required int id,
    required String title,
    required String body,
  }) async {
    if (_isAndroid || _isIOS) {
      await initialize();
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: _androidDetails,
          iOS: _darwinDetails,
        ),
      );
    }
  }

  Future<bool> _canScheduleExactAlarms() async {
    if (!_isAndroid) return true;
    try {
      final value = await _systemChannel.invokeMethod<bool>(
        'canScheduleExactAlarms',
      );
      return value ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> _scheduleOne({
    required int reminderId,
    required int minuteOfDay,
    required String title,
    required String body,
    required bool canExact,
  }) async {
    final now = DateTime.now();
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      minuteOfDay ~/ 60,
      minuteOfDay % 60,
    );
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    await _plugin.zonedSchedule(
      id: reminderId,
      title: title,
      body: body,
      scheduledDate: scheduled,
      notificationDetails: const NotificationDetails(
        android: _androidDetails,
        iOS: _darwinDetails,
      ),
      androidScheduleMode: canExact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: 'habit_reminder',
    );
  }
}

String reminderBody(String habitName) => '今天还有「$habitName」待完成';
