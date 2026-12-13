import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../domain/models.dart';
import '../../domain/reminder_rules.dart';
import '../app_identity.dart';

typedef ActiveReminder = ReminderPlanInput;

abstract interface class NotificationService {
  Future<PermissionCapability> requestPermission();

  Future<PermissionCapability> getCapability();

  Future<void> sync({
    required List<ActiveReminder> activeReminders,
    Map<String, dynamic> planner = const {},
  });

  Future<void> cancel(int reminderId);

  Future<void> notifyNow({
    required int id,
    required String title,
    required String body,
  });
}

typedef _Alert = ({
  String title,
  String body,
  String payload,
  tz.TZDateTime time,
});

class LocalNotificationService implements NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();
  static const _systemChannel = MethodChannel('xingzhi/system');
  static const _plannerPrefix = 'xingzhi/planner/v1/';
  static const _androidDetails = AndroidNotificationDetails(
    'habit_reminders',
    '习惯提醒',
    channelDescription: '$androidAppName的定时提醒与额度预警',
    importance: Importance.high,
    priority: Priority.high,
  );
  static const _details = NotificationDetails(
    android: _androidDetails,
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    ),
  );

  bool _initialized = false;
  Future<void>? _initializing;
  Future<void> _mutations = Future.value();

  Future<void> initialize() async {
    if (!_isAndroid && !_isIOS) return;
    await _initializePlugin();
    await _refreshLocalTimeZone();
  }

  Future<void> _initializePlugin() async {
    if (_initialized) return;
    final existing = _initializing;
    if (existing != null) return existing;
    final initializing = _doInitializePlugin();
    _initializing = initializing;
    try {
      await initializing;
    } finally {
      _initializing = null;
    }
  }

  Future<void> _doInitializePlugin() async {
    tz_data.initializeTimeZones();
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('ic_notification'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );
    await _plugin.initialize(settings: settings);
    if (_isAndroid) {
      // Reuse the channel ID so Android keeps the user's notification settings.
      final android = _android;
      try {
        await android?.createNotificationChannel(
          AndroidNotificationChannel(
            _androidDetails.channelId,
            _androidDetails.channelName,
            description: _androidDetails.channelDescription,
            importance: _androidDetails.importance,
          ),
        );
      } on PlatformException catch (error) {
        // Delivery can still create a missing channel on demand.
        debugPrint('无法更新提醒渠道描述：${error.code}');
      }
    }
    _initialized = true;
  }

  Future<void> _refreshLocalTimeZone() async {
    try {
      final name = await _systemChannel.invokeMethod<String>('getTimeZone');
      if (name == null || name.trim().isEmpty) {
        throw StateError('设备未返回时区标识');
      }
      tz.setLocalLocation(tz.getLocation(name.trim()));
    } catch (error) {
      // An absent/unknown zone must never silently schedule notifications in UTC.
      throw PlatformException(
        code: 'time_zone_unavailable',
        message: '无法确定设备本地时区，提醒排程已暂停',
        details: error.toString(),
      );
    }
  }

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  bool get _isIOS => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  @override
  Future<PermissionCapability> requestPermission() async {
    try {
      if (_isAndroid || _isIOS) await _initializePlugin();
      if (_isAndroid) {
        final granted = await _android?.requestNotificationsPermission();
        if (granted != true) return PermissionCapability.unavailable;
        try {
          await _systemChannel.invokeMethod<bool>('requestExactAlarm');
        } on Exception catch (error) {
          debugPrint('精确闹钟权限申请失败，将检查降级能力：$error');
        }
        return await getCapability();
      }
      if (_isIOS) {
        final granted = await _ios?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        if (granted != true) return PermissionCapability.unavailable;
        return await getCapability();
      }
      return PermissionCapability.unavailable;
    } on Exception {
      return PermissionCapability.unavailable;
    }
  }

  @override
  Future<PermissionCapability> getCapability() async {
    try {
      if (!_isAndroid && !_isIOS) return PermissionCapability.unavailable;
      await _initializePlugin();
      final capability = await _permissionCapability();
      if (capability == PermissionCapability.unavailable) return capability;
      try {
        await _refreshLocalTimeZone();
      } on PlatformException catch (error) {
        debugPrint('${error.code}: ${error.message}');
        return PermissionCapability.degraded;
      }
      return capability;
    } on Exception {
      return PermissionCapability.unavailable;
    }
  }

  // A denied permission is definitive. A failed platform query must leave
  // existing schedules intact until the next successful refresh.
  Future<PermissionCapability> _permissionCapability() async {
    if (_isAndroid) {
      if (await _android!.areNotificationsEnabled() != true) {
        return PermissionCapability.unavailable;
      }
      return await _canScheduleExactAlarms()
          ? PermissionCapability.available
          : PermissionCapability.degraded;
    }
    final settings = await _ios!.checkPermissions();
    if (settings?.isEnabled != true) return PermissionCapability.unavailable;
    return settings!.isProvisionalEnabled || !settings.isAlertEnabled
        ? PermissionCapability.degraded
        : PermissionCapability.available;
  }

  @override
  Future<void> sync({
    required List<ActiveReminder> activeReminders,
    Map<String, dynamic> planner = const {},
  }) => _serialize(() => _sync(activeReminders, planner));

  Future<void> _sync(
    List<ActiveReminder> activeReminders,
    Map<String, dynamic> planner,
  ) async {
    if (!_isAndroid && !_isIOS) return;
    await _initializePlugin();
    final pending = await _plugin.pendingNotificationRequests();
    final foreign = pending
        .where((request) => !_owns(request.payload))
        .toList();
    final ownedIds = {
      for (final request in pending.where((r) => _owns(r.payload))) request.id,
    };
    final timer = planner['timer'];
    final end = timer?['endsAt'] as int?;
    final dates = (planner['dates'] as List? ?? const []).where(
      (row) => row['remind'] == true,
    );
    if ((activeReminders.isEmpty && dates.isEmpty && end == null) ||
        await _permissionCapability() == PermissionCapability.unavailable) {
      for (final id in ownedIds) {
        await _plugin.cancel(id: id);
      }
      return;
    }

    await _refreshLocalTimeZone();
    var canExact = await _canScheduleExactAlarms();
    final blockedIds = <int>{
      ...foreign.map((request) => request.id),
      for (final active in await _plugin.getActiveNotifications())
        if (active.id != null && !_owns(active.payload)) active.id!,
    };
    final now = tz.TZDateTime.now(tz.local);
    final limit = _isIOS ? (64 - foreign.length).clamp(0, 64) : 64;
    final desired = <int, _Alert>{};
    int plannerId(String payload) =>
        _allocateId(payload.hashCode, 0x10000000, 0x0fffffff, blockedIds);
    if (limit > 0 && end != null && end > now.millisecondsSinceEpoch) {
      final payload = '${_plannerPrefix}timer/${timer['id']}';
      final rest = timer['mode'] == 'break';
      desired[plannerId(payload)] = (
        title: rest ? '休息结束' : '专注完成',
        body: rest ? '准备好时，开始下一轮。' : '这一轮结束了，休息一下吧。',
        payload: payload,
        time: tz.TZDateTime.fromMillisecondsSinceEpoch(tz.local, end),
      );
    }
    final capacity = limit - desired.length;
    final plan = buildReminderPlan(
      inputs: activeReminders,
      localNow: now,
      limit: capacity,
    );
    final upcoming = <int, _Alert>{};
    for (final item in plan) {
      final scheduled = tz.TZDateTime(
        tz.local,
        item.scheduledAt.year,
        item.scheduledAt.month,
        item.scheduledAt.day,
        item.scheduledAt.hour,
        item.scheduledAt.minute,
      );
      if (!scheduled.isAfter(tz.TZDateTime.now(tz.local))) continue;
      final id = _allocateId(
        item.id,
        reminderPlanIdBase,
        reminderPlanIdMask,
        blockedIds,
      );
      upcoming[id] = (
        title: item.title,
        body: item.body,
        payload: item.payload,
        time: scheduled,
      );
    }
    for (final row in dates) {
      final day = DateTime.parse(row['date']);
      final time = tz.TZDateTime(tz.local, day.year, day.month, day.day, 9);
      if (!time.isAfter(now)) continue;
      final payload = '${_plannerPrefix}date/${row['id']}';
      upcoming[plannerId(payload)] = (
        title: row['title'] as String,
        body: '今天就是这一天。',
        payload: payload,
        time: time,
      );
    }
    final entries = upcoming.entries.toList()
      ..sort((a, b) => a.value.time.compareTo(b.value.time));
    desired.addEntries(entries.take(capacity));

    final obsolete = ownedIds.difference(desired.keys.toSet()).toList();
    var occupied = pending.length;
    for (final entry in desired.entries) {
      final id = entry.key;
      final item = entry.value;
      // Scheduling with an existing identifier replaces that request in place.
      // When iOS is full, free just the slot needed for the next replacement.
      if (_isIOS && !ownedIds.contains(id) && occupied >= 64) {
        await _plugin.cancel(id: obsolete.removeLast());
        occupied--;
      }
      try {
        await _schedule(item, id, canExact: canExact);
      } on PlatformException catch (error) {
        if (!_isAndroid ||
            !canExact ||
            error.code != 'exact_alarms_not_permitted') {
          rethrow;
        }
        // Permission can be revoked between checking it and scheduling.
        canExact = false;
        await _schedule(item, id, canExact: false);
      }
      if (!ownedIds.contains(id)) occupied++;
    }
    for (final id in obsolete) {
      await _plugin.cancel(id: id);
    }
  }

  @override
  Future<void> cancel(int reminderId) => _serialize(() async {
    if (!_isAndroid && !_isIOS) return;
    await _initializePlugin();
    for (final request in await _plugin.pendingNotificationRequests()) {
      final payload = request.payload;
      if (payload?.startsWith('$reminderPlanPayloadPrefix$reminderId/') ==
              true ||
          (payload == 'habit_reminder' && request.id == reminderId)) {
        await _plugin.cancel(id: request.id);
      }
    }
  });

  @override
  Future<void> notifyNow({
    required int id,
    required String title,
    required String body,
  }) => _serialize(() async {
    if (_isAndroid || _isIOS) {
      await _initializePlugin();
      final blockedIds = <int>{
        for (final request in await _plugin.pendingNotificationRequests())
          request.id,
        for (final active in await _plugin.getActiveNotifications())
          if (active.id != null) active.id!,
      };
      // Threshold alerts and planned reminders use disjoint signed-32-bit-safe
      // namespaces. Avoid any surviving v1 request IDs as well.
      final notificationId = _allocateId(
        id,
        0x20000000,
        0x1fffffff,
        blockedIds,
      );
      await _plugin.show(
        id: notificationId,
        title: title,
        body: body,
        notificationDetails: _details,
        payload: 'xingzhi/threshold/v1/$id',
      );
    }
  });

  static bool _owns(String? payload) =>
      payload == 'habit_reminder' ||
      payload?.startsWith(_plannerPrefix) == true ||
      payload?.startsWith(reminderPlanPayloadPrefix) == true;

  Future<void> _serialize(Future<void> Function() action) {
    final next = _mutations.then((_) => action());
    _mutations = next.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {},
    );
    return next;
  }

  static int _allocateId(int preferred, int base, int mask, Set<int> blocked) {
    var id = base | (preferred & mask);
    while (!blocked.add(id)) {
      id = base | ((id + 1) & mask);
    }
    return id;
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

  Future<void> _schedule(_Alert plan, int id, {required bool canExact}) async {
    await _plugin.zonedSchedule(
      id: id,
      title: plan.title,
      body: plan.body,
      scheduledDate: plan.time,
      notificationDetails: _details,
      androidScheduleMode: canExact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      payload: plan.payload,
    );
  }
}

Future<void> openNotificationSettings() async {
  if (kIsWeb ||
      (defaultTargetPlatform != TargetPlatform.android &&
          defaultTargetPlatform != TargetPlatform.iOS)) {
    throw UnsupportedError('通知设置仅支持 Android / iOS');
  }
  final opened = await const MethodChannel('xingzhi/system')
      .invokeMethod<bool>('openNotificationSettings');
  if (opened != true) {
    throw PlatformException(code: 'settings_unavailable', message: '无法打开通知设置');
  }
}
