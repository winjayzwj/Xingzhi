import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:xingzhi/core/notifications/notification_service.dart';
import 'package:xingzhi/domain/cycle.dart';
import 'package:xingzhi/domain/models.dart';
import 'package:xingzhi/domain/reminder_rules.dart';

Habit _habit({
  int id = 1,
  HabitType type = HabitType.goal,
  PeriodType period = PeriodType.daily,
  int target = 1,
  List<int> weekdays = const [1, 2, 3, 4, 5, 6, 7],
  int? archivedAt,
  DateTime? created,
}) => Habit(
  id: id,
  name: '习惯$id',
  type: type,
  period: period,
  target: target,
  weekdays: weekdays,
  archivedAt: archivedAt,
  createdAt: (created ?? DateTime(2020)).millisecondsSinceEpoch,
  updatedAt: DateTime(2020).millisecondsSinceEpoch,
);

ReminderPlanInput _input(
  Habit habit, {
  int? id = 1,
  int minute = 9 * 60,
  bool enabled = true,
  List<HabitEvent> events = const [],
}) => ReminderPlanInput(
  reminder: Reminder(
    id: id,
    habitId: habit.id!,
    minuteOfDay: minute,
    enabled: enabled,
  ),
  habit: habit,
  events: events,
);

HabitEvent _event(Habit habit, DateTime day, {int? habitId, String? key}) =>
    HabitEvent(
      habitId: habitId ?? habit.id!,
      cycleKey: key ?? cycleKeyFor(habit.period, day),
      localDate: dateKeyLocal(day),
      occurredAtEpochMillis: day.millisecondsSinceEpoch,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('pure reminder planning', () {
    test(
      'completed daily goal skips every time today but preplans tomorrow',
      () {
        final habit = _habit(target: 2);
        final today = DateTime(2026, 10, 14, 8);
        final events = [_event(habit, today), _event(habit, today)];
        final plan = buildReminderPlan(
          inputs: [
            _input(habit, events: events),
            _input(habit, id: 2, minute: 20 * 60, events: events),
          ],
          localNow: today,
          days: 3,
        );
        expect(plan.map((p) => p.scheduledAt), [
          DateTime(2026, 10, 15, 9),
          DateTime(2026, 10, 15, 20),
          DateTime(2026, 10, 16, 9),
          DateTime(2026, 10, 16, 20),
        ]);
      },
    );

    test(
      'completed weekly goal resumes next Monday across ISO year boundary',
      () {
        final habit = _habit(period: PeriodType.weekly);
        final now = DateTime(2026, 12, 31, 8);
        final plan = buildReminderPlan(
          inputs: [
            _input(habit, events: [_event(habit, now)]),
          ],
          localNow: now,
          days: 7,
        );
        expect(plan.first.scheduledAt, DateTime(2027, 1, 4, 9));
        expect(plan.first.cycleKey, '2027-W01');
      },
    );

    test('completed monthly goal resumes on first day of next month', () {
      final habit = _habit(period: PeriodType.monthly);
      final now = DateTime(2026, 10, 31, 8);
      final plan = buildReminderPlan(
        inputs: [
          _input(habit, events: [_event(habit, now)]),
        ],
        localNow: now,
        days: 3,
      );
      expect(plan.map((p) => p.scheduledAt), [
        DateTime(2026, 11, 1, 9),
        DateTime(2026, 11, 2, 9),
      ]);
      expect(plan.first.body, contains('本月'));
    });

    test('once stops only when its goal target is reached', () {
      final habit = _habit(period: PeriodType.once, target: 2);
      final now = DateTime(2026, 10, 14, 8);
      final event = _event(habit, DateTime(2026, 9, 1));
      expect(
        buildReminderPlan(
          inputs: [
            _input(habit, events: [event]),
          ],
          localNow: now,
        ),
        isNotEmpty,
      );
      expect(
        buildReminderPlan(
          inputs: [
            _input(habit, events: [event, event]),
          ],
          localNow: now,
        ),
        isEmpty,
      );
    });

    test(
      'quota keeps reminders when exhausted and never asks to complete it',
      () {
        final now = DateTime(2026, 10, 14, 8);
        for (final period in PeriodType.values) {
          final habit = _habit(type: HabitType.quota, period: period);
          final plan = buildReminderPlan(
            inputs: [
              _input(habit, events: [_event(habit, now), _event(habit, now)]),
            ],
            localNow: now,
            days: 2,
          );
          expect(plan, hasLength(2));
          expect(plan.first.body, contains('额度'));
          expect(plan.first.body, isNot(contains('待完成')));
          expect(plan.first.body, isNot(contains('尚未完成')));
        }
      },
    );

    test('daily weekdays skip rest days and already-passed times', () {
      final habit = _habit(weekdays: [1, 3]);
      final plan = buildReminderPlan(
        inputs: [_input(habit)],
        localNow: DateTime(2026, 10, 14, 20),
        days: 8,
      );
      expect(plan.map((p) => p.scheduledAt), [
        DateTime(2026, 10, 19, 9),
        DateTime(2026, 10, 21, 9),
      ]);
      expect(
        buildReminderPlan(
          inputs: [_input(_habit(weekdays: []))],
          localNow: DateTime(2026, 10, 14),
        ),
        isEmpty,
      );
    });

    test('weekdays belong to daily frequency only', () {
      final plan = buildReminderPlan(
        inputs: [
          _input(_habit(period: PeriodType.weekly, weekdays: [1])),
        ],
        localNow: DateTime(2026, 10, 14, 8),
        days: 2,
      );
      expect(plan, hasLength(2));
    });

    test(
      'archived, disabled, invalid minutes and unrelated habits are filtered',
      () {
        final habit = _habit();
        final now = DateTime(2026, 10, 14, 8);
        expect(
          buildReminderPlan(
            inputs: [
              _input(_habit(archivedAt: now.millisecondsSinceEpoch)),
              _input(habit, enabled: false),
              _input(habit, minute: -1),
              _input(habit, minute: 1440),
              ReminderPlanInput(
                reminder: const Reminder(id: 2, habitId: 9, minuteOfDay: 540),
                habit: habit,
              ),
            ],
            localNow: now,
          ),
          isEmpty,
        );
      },
    );

    test('other habits and cycles do not complete this goal', () {
      final habit = _habit();
      final now = DateTime(2026, 10, 14, 8);
      final plan = buildReminderPlan(
        inputs: [
          _input(
            habit,
            events: [
              _event(habit, now, habitId: 2),
              _event(habit, now, key: '2026-10-13'),
            ],
          ),
        ],
        localNow: now,
        days: 2,
      );
      expect(plan, hasLength(2));
      expect(plan.first.scheduledAt, DateTime(2026, 10, 14, 9));
    });

    test('no schedule before creation or at the exact current minute', () {
      final now = DateTime(2026, 10, 14, 9);
      final plan = buildReminderPlan(
        inputs: [_input(_habit(created: DateTime(2026, 10, 15, 12)))],
        localNow: now,
        days: 4,
      );
      expect(plan.first.scheduledAt, DateTime(2026, 10, 16, 9));
      expect(
        buildReminderPlan(
          inputs: [_input(_habit())],
          localNow: now,
          days: 2,
        ).single.scheduledAt,
        DateTime(2026, 10, 15, 9),
      );
    });

    test(
      'earliest 64 across habits, independent of input order with unique IDs',
      () {
        final inputs = [
          for (var id = 1; id <= 4; id++) _input(_habit(id: id), id: id),
        ];
        final now = DateTime(2026, 10, 14, 8);
        final plan = buildReminderPlan(inputs: inputs, localNow: now);
        final reversed = buildReminderPlan(
          inputs: inputs.reversed.toList(),
          localNow: now,
        );
        expect(plan, hasLength(64));
        expect(plan.take(4).map((p) => p.habitId), [1, 2, 3, 4]);
        expect(plan.last.scheduledAt, DateTime(2026, 10, 29, 9));
        expect(plan.map((p) => p.id), reversed.map((p) => p.id));
        expect(plan.map((p) => p.payload), reversed.map((p) => p.payload));
        expect(plan.map((p) => p.id).toSet(), hasLength(64));
        expect(
          plan.every((p) => p.id >= reminderPlanIdBase && p.id <= 0x7fffffff),
          isTrue,
        );
      },
    );

    test(
      'equal-time slots take turns by habit and duplicate inputs coalesce',
      () {
        final input = _input(_habit(id: 2), id: 90);
        final plan = buildReminderPlan(
          inputs: [
            for (var id = 1; id <= 70; id++) _input(_habit(), id: id),
            input,
            input,
          ],
          localNow: DateTime(2026, 10, 14, 8),
          days: 1,
          limit: 2,
        );
        expect(plan.map((p) => p.habitId), [1, 2]);
        expect(
          buildReminderPlan(
            inputs: [input, input],
            localNow: DateTime(2026, 10, 14, 8),
            days: 1,
          ),
          hasLength(1),
        );
      },
    );

    test('30 calendar days and 64 requests remain hard caps', () {
      final now = DateTime(2026, 12, 31, 8);
      final input = _input(_habit());
      final plan = buildReminderPlan(
        inputs: [input],
        localNow: now,
        days: 100,
        limit: 1000,
      );
      expect(plan, hasLength(30));
      expect(plan.last.scheduledAt, DateTime(2027, 1, 29, 9));
      expect(
        buildReminderPlan(inputs: [input], localNow: now, days: 0),
        isEmpty,
      );
      expect(
        buildReminderPlan(inputs: [input], localNow: now, limit: -1),
        isEmpty,
      );
    });

    test(
      'unsaved reminder identities avoid the v1 habitId * 1000 collision',
      () {
        final plan = buildReminderPlan(
          inputs: [
            _input(_habit(), id: null, minute: 1439),
            _input(_habit(id: 2), id: null, minute: 439),
          ],
          localNow: DateTime(2026, 10, 14),
          days: 1,
        );
        expect(plan.map((p) => p.reminderId).toSet(), hasLength(2));
        expect(plan.map((p) => p.id).toSet(), hasLength(2));
      },
    );

    test('real hash collisions are resolved deterministically', () {
      final inputs = [
        _input(_habit(id: 11), id: 794723),
        _input(_habit(id: 27), id: 130504),
      ];
      final now = DateTime(2026, 10, 14, 8);
      final plan = buildReminderPlan(inputs: inputs, localNow: now, days: 1);
      final reversed = buildReminderPlan(
        inputs: inputs.reversed.toList(),
        localNow: now,
        days: 1,
      );
      expect(plan.map((p) => p.id), [
        reminderPlanIdBase | 1033173218,
        (reminderPlanIdBase | 1033173218) + 1,
      ]);
      expect(plan.map((p) => p.id), reversed.map((p) => p.id));
    });

    test(
      'DST fall-back preserves consecutive calendar dates and reminder hour',
      () {
        tz_data.initializeTimeZones();
        final now = tz.TZDateTime(
          tz.getLocation('America/New_York'),
          2026,
          10,
          31,
          13,
        );
        final plan = buildReminderPlan(
          inputs: [_input(_habit())],
          localNow: now,
          days: 4,
        );
        expect(plan.map((p) => dateKeyLocal(p.scheduledAt)), [
          '2026-11-01',
          '2026-11-02',
          '2026-11-03',
        ]);
        expect(plan.every((p) => p.scheduledAt.hour == 9), isTrue);
      },
    );
  });

  group('notification bridge', () {
    const pluginChannel = MethodChannel(
      'dexterous.com/flutter/local_notifications',
    );
    const systemChannel = MethodChannel('xingzhi/system');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    late List<Map<String, Object?>> pending;
    late List<Map<String, Object?>> active;
    late List<MethodCall> calls;
    late List<String> systemCalls;
    late bool canExact;
    late bool enabled;
    late bool failExactOnce;
    late bool rejectSchedule;
    late String zone;

    setUp(() {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      pending = [];
      active = [];
      calls = [];
      systemCalls = [];
      canExact = true;
      enabled = true;
      failExactOnce = false;
      rejectSchedule = false;
      zone = 'Asia/Shanghai';
      messenger.setMockMethodCallHandler(systemChannel, (call) async {
        systemCalls.add(call.method);
        return switch (call.method) {
          'getTimeZone' => zone,
          'canScheduleExactAlarms' => canExact,
          'requestExactAlarm' || 'openNotificationSettings' => true,
          _ => throw MissingPluginException(),
        };
      });
      messenger.setMockMethodCallHandler(pluginChannel, (call) async {
        calls.add(call);
        switch (call.method) {
          case 'initialize':
            return true;
          case 'createNotificationChannel':
            return null;
          case 'areNotificationsEnabled':
            return enabled;
          case 'checkPermissions':
            return {'isEnabled': enabled, 'isAlertEnabled': true};
          case 'requestNotificationsPermission':
          case 'requestPermissions':
            return enabled;
          case 'pendingNotificationRequests':
            return [...pending];
          case 'getActiveNotifications':
            return [...active];
          case 'cancel':
            final argument = call.arguments;
            final id = argument is Map ? argument['id'] : argument;
            pending.removeWhere((request) => request['id'] == id);
            active.removeWhere((request) => request['id'] == id);
            return null;
          case 'zonedSchedule':
            final args = Map<String, Object?>.from(call.arguments as Map);
            if (rejectSchedule) {
              throw PlatformException(code: 'schedule_failed');
            }
            if (failExactOnce &&
                (args['platformSpecifics'] as Map)['scheduleMode'] ==
                    'exactAllowWhileIdle') {
              failExactOnce = false;
              canExact = false;
              throw PlatformException(code: 'exact_alarms_not_permitted');
            }
            pending.removeWhere((entry) => entry['id'] == args['id']);
            pending.add(args);
            return null;
          case 'show':
            active.add(Map<String, Object?>.from(call.arguments as Map));
            return null;
          default:
            throw MissingPluginException(call.method);
        }
      });
    });

    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
      messenger.setMockMethodCallHandler(pluginChannel, null);
      messenger.setMockMethodCallHandler(systemChannel, null);
    });

    test('初始化沿用提醒渠道 ID 更新小习惯描述，不删除渠道或请求权限', () async {
      final service = LocalNotificationService();
      await Future.wait([service.initialize(), service.initialize()]);
      await service.initialize();
      expect(calls.map((c) => c.method), [
        'initialize',
        'createNotificationChannel',
      ]);
      final channel = calls.last.arguments as Map;
      expect(channel['id'], 'habit_reminders');
      expect(channel['name'], '习惯提醒');
      expect(channel['description'], '小习惯的定时提醒与额度预警');
      expect(channel['importance'], Importance.high.value);
      expect(systemCalls, isNot(contains('requestExactAlarm')));
    });

    test('计时、倒数日及习惯提醒共存，暂停计时仅撤回其提醒', () async {
      final service = LocalNotificationService();
      final inputs = [
        ActiveReminder(
          reminder: const Reminder(id: 1, habitId: 1, minuteOfDay: 540),
          habit: _habit(),
        ),
      ];
      final dates = [
        {'id': 'event', 'date': '2099-01-11', 'title': '考试', 'remind': true},
        {'id': 'past', 'date': '2000-01-01', 'title': '过去', 'remind': true},
        {'id': 'off', 'date': '2099-01-12', 'title': '关闭', 'remind': false},
      ];
      final timer = <String, dynamic>{
        'id': 'event',
        'mode': 'quick',
        'endsAt': DateTime.now()
            .add(const Duration(minutes: 5))
            .millisecondsSinceEpoch,
      };
      final planner = {'timer': timer, 'dates': dates};
      await service.sync(activeReminders: inputs, planner: planner);
      final ids = {for (final p in pending) p['payload']: p['id']};
      expect(ids.values.toSet(), hasLength(pending.length));
      expect(ids.keys, contains('xingzhi/planner/v1/timer/event'));
      final date = pending.singleWhere(
        (p) => p['payload'] == 'xingzhi/planner/v1/date/event',
      );
      expect(date['scheduledDateTime'], startsWith('2099-01-11T09:00'));
      expect(
        pending.where((p) => p['payload'].toString().contains('/date/')),
        hasLength(1),
      );
      timer['endsAt'] = null;
      await service.sync(activeReminders: inputs, planner: planner);
      ids.remove('xingzhi/planner/v1/timer/event');
      expect({for (final p in pending) p['payload']: p['id']}, ids);
      await service.sync(activeReminders: [], planner: planner);
      expect(pending.single['id'], date['id']);
      enabled = false;
      await service.sync(activeReminders: [], planner: planner);
      expect(pending, isEmpty);
      expect(systemCalls, isNot(contains('requestExactAlarm')));
    });

    test('capability reflects exact permission rather than the settings request result', () async {
      canExact = false;
      final service = LocalNotificationService();
      expect(await service.getCapability(), PermissionCapability.degraded);
      expect(await service.requestPermission(), PermissionCapability.degraded);
      expect(systemCalls, contains('requestExactAlarm'));
      canExact = true;
      expect(await service.getCapability(), PermissionCapability.available);
      expect(tz.local.name, 'Asia/Shanghai');
      enabled = false;
      expect(await service.getCapability(), PermissionCapability.unavailable);
    });

    test(
      'unknown native time zone reports degradation and refuses UTC scheduling',
      () async {
        final activeReminders = [
          ActiveReminder(
            reminder: const Reminder(id: 1, habitId: 1, minuteOfDay: 1439),
            habit: _habit(),
          ),
        ];
        final existing = {
          'id': 0x40000001,
          'payload': '${reminderPlanPayloadPrefix}1/1/2026-12-04/1439',
        };
        pending.add(existing);
        zone = 'Unknown/DeviceZone';
        final service = LocalNotificationService();
        expect(await service.getCapability(), PermissionCapability.degraded);
        await expectLater(
          service.sync(activeReminders: activeReminders),
          throwsA(
            isA<PlatformException>().having(
              (e) => e.code,
              'code',
              'time_zone_unavailable',
            ),
          ),
        );
        expect(pending, [existing]);
        expect(calls.where((c) => c.method == 'cancel'), isEmpty);
        expect(calls.where((c) => c.method == 'zonedSchedule'), isEmpty);
        zone = 'Asia/Shanghai';
        await service.sync(activeReminders: activeReminders);
        expect(calls.where((c) => c.method == 'zonedSchedule'), isNotEmpty);
      },
    );

    test('failed Android replacement leaves old schedules until a successful refresh', () async {
      final existing = {'id': 7, 'payload': 'habit_reminder'};
      pending.add(existing);
      final inputs = [
        ActiveReminder(
          reminder: const Reminder(id: 7, habitId: 1, minuteOfDay: 540),
          habit: _habit(),
        ),
      ];
      final service = LocalNotificationService();
      rejectSchedule = true;
      await expectLater(
        service.sync(activeReminders: inputs),
        throwsA(isA<PlatformException>()),
      );
      expect(pending, [existing]);
      rejectSchedule = false;
      await service.sync(activeReminders: inputs);
      expect(pending, isNotEmpty);
      expect(pending, isNot(contains(existing)));
      final ids = pending.map((item) => item['id']).toSet();
      await service.sync(activeReminders: inputs);
      expect(pending.map((item) => item['id']).toSet(), ids);
      expect(pending.length, ids.length);
      enabled = false;
      await service.sync(activeReminders: inputs);
      expect(pending, isEmpty);
    });

    test(
      'failed full iOS replacement releases at most one obsolete slot',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        IOSFlutterLocalNotificationsPlugin.registerWith();
        pending.addAll([
          for (var id = 0; id < 62; id++) {'id': id, 'payload': 'foreign'},
          for (var id = 62; id < 64; id++)
            {'id': id, 'payload': 'habit_reminder'},
        ]);
        final service = LocalNotificationService();
        final inputs = [
          ActiveReminder(
            reminder: const Reminder(id: 1, habitId: 1, minuteOfDay: 540),
            habit: _habit(),
          ),
        ];
        rejectSchedule = true;
        await expectLater(
          service.sync(activeReminders: inputs),
          throwsA(isA<PlatformException>()),
        );
        expect(pending, hasLength(63));
        expect(
          pending.where((item) => item['payload'] == 'habit_reminder'),
          hasLength(1),
        );
        rejectSchedule = false;
        await service.sync(activeReminders: inputs);
        expect(pending, hasLength(64));
        expect(
          pending.where((item) => item['payload'] == 'foreign'),
          hasLength(62),
        );
      },
    );

    test('revoked exact permission retries once then continues with inexact scheduling', () async {
      failExactOnce = true;
      final service = LocalNotificationService();
      await service.sync(
        activeReminders: [
          ActiveReminder(
            reminder: const Reminder(id: 1, habitId: 1, minuteOfDay: 1439),
            habit: _habit(),
          ),
        ],
      );
      final scheduled = calls
          .where((c) => c.method == 'zonedSchedule')
          .toList();
      expect(
        scheduled.first.arguments['platformSpecifics']['scheduleMode'],
        'exactAllowWhileIdle',
      );
      expect(
        scheduled
            .skip(1)
            .every(
              (c) =>
                  c.arguments['platformSpecifics']['scheduleMode'] ==
                  'inexactAllowWhileIdle',
            ),
        isTrue,
      );
      expect(pending.length, scheduled.length - 1);
      expect(await service.getCapability(), PermissionCapability.degraded);
    });

    test('sync migrates v1, rebuilds owned requests and preserves threshold alerts', () async {
      pending.addAll([
        {'id': 7, 'payload': 'habit_reminder'},
        {
          'id': 0x40000003,
          'payload': '${reminderPlanPayloadPrefix}7/1/2026-10-14/540',
        },
        {'id': 42, 'payload': 'another_feature'},
      ]);
      final service = LocalNotificationService();
      await service.notifyNow(id: 7, title: '律己提醒', body: '进入临界额度');
      final thresholdId = active.single['id'];
      await service.sync(
        activeReminders: [
          ActiveReminder(
            reminder: const Reminder(id: 7, habitId: 1, minuteOfDay: 1439),
            habit: _habit(),
          ),
        ],
      );
      expect(pending.where((p) => p['payload'] == 'habit_reminder'), isEmpty);
      expect(pending.any((p) => p['payload'] == 'another_feature'), isTrue);
      expect(active.single['id'], thresholdId);
      final scheduled = calls.where((c) => c.method == 'zonedSchedule');
      expect(scheduled, isNotEmpty);
      expect(
        scheduled.every(
          (c) => !(c.arguments as Map).containsKey('matchDateTimeComponents'),
        ),
        isTrue,
      );
      expect(
        scheduled.every(
          (c) => (c.arguments as Map)['timeZoneName'] == 'Asia/Shanghai',
        ),
        isTrue,
      );
      await service.sync(activeReminders: []);
      expect(pending.single['payload'], 'another_feature');
      expect(active.single['id'], thresholdId);
    });

    test(
      'cancel logical reminder cancels its v1/v2 occurrences only',
      () async {
        pending.addAll([
          {'id': 7, 'payload': 'habit_reminder'},
          {
            'id': 0x40000001,
            'payload': '${reminderPlanPayloadPrefix}7/1/date/540',
          },
          {
            'id': 0x40000002,
            'payload': '${reminderPlanPayloadPrefix}70/1/date/540',
          },
          {'id': 8, 'payload': 'habit_reminder'},
        ]);
        final service = LocalNotificationService();
        await service.notifyNow(id: 7, title: '阈值', body: '临界');
        await service.cancel(7);
        expect(pending.map((p) => p['id']), [0x40000002, 8]);
        expect(active, hasLength(1));
      },
    );

    test(
      'iOS respects foreign pending capacity and emits only one-shot triggers',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        IOSFlutterLocalNotificationsPlugin.registerWith();
        pending.addAll([
          for (var id = 1; id <= 63; id++) {'id': id, 'payload': 'foreign'},
        ]);
        await LocalNotificationService().sync(
          activeReminders: [
            ActiveReminder(
              reminder: const Reminder(id: 100, habitId: 1, minuteOfDay: 1439),
              habit: _habit(),
            ),
          ],
        );
        expect(pending, hasLength(64));
        expect(calls.where((c) => c.method == 'zonedSchedule'), hasLength(1));
        expect(
          (calls.lastWhere((c) => c.method == 'zonedSchedule').arguments as Map)
              .containsKey('matchDateTimeComponents'),
          isFalse,
        );
      },
    );

    test('top-level settings uses native channel and propagates unsupported platforms', () async {
      await openNotificationSettings();
      expect(systemCalls.last, 'openNotificationSettings');
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      await expectLater(openNotificationSettings(), throwsUnsupportedError);
    });
  });
}
