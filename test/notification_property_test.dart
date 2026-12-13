import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingzhi/core/notifications/notification_service.dart';
import 'package:xingzhi/domain/cycle.dart';
import 'package:xingzhi/domain/models.dart';
import 'package:xingzhi/domain/reminder_rules.dart';

ActiveReminder _input(
  int h,
  int? id, {
  int minute = 540,
  bool enabled = true,
}) => ActiveReminder(
  reminder: Reminder(id: id, habitId: h, minuteOfDay: minute, enabled: enabled),
  habit: Habit(
    id: h,
    name: '习惯 $h',
    type: HabitType.goal,
    period: PeriodType.daily,
    target: 1,
    createdAt: 0,
    updatedAt: 0,
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('重复、乱序、碰撞和相同时间下计划确定、均衡且有界', () {
    final random = Random(145);
    final now = DateTime(2026, 10, 14, 8);
    final inputs = [
      _input(11, 794723),
      _input(27, 130504),
      _input(1, null, minute: 1439),
      _input(2, null, minute: 439),
      _input(8, 1, enabled: false),
      _input(9, 2, minute: 1440),
    ];
    for (var i = 0; i < 70; i++) {
      final days = i == 0 ? 1 : 1 + random.nextInt(45);
      final limit = i == 0 ? 64 : 1 + random.nextInt(100);
      List<PlannedReminder> plan(List<ActiveReminder> rows) =>
          buildReminderPlan(
            inputs: rows,
            localNow: now,
            days: days,
            limit: limit,
          );
      final expected = plan(inputs),
          actual = plan([...inputs, ...inputs]..shuffle(random));
      expect(
        actual.map((p) => (p.id, p.payload)),
        expected.map((p) => (p.id, p.payload)),
      );
      expect(actual.map((p) => p.id).toSet(), hasLength(actual.length));
      expect(actual.length, lessThanOrEqualTo(min(64, limit)));
      expect(actual.map((p) => p.habitId).take(2), [11, 27].take(limit));
      for (final item in actual) {
        expect(item.id, inInclusiveRange(0x40000000, 0x7fffffff));
        expect(
          item.scheduledAt.isAfter(now) &&
              item.scheduledAt.isBefore(DateTime(2026, 10, 14 + min(30, days))),
          isTrue,
        );
        expect(item.habitId, isNot(anyOf(8, 9)));
      }
      inputs.add(_input(11, 100 + i));
    }
  });

  test('各周期仅跳过已完成目标的本周期，律己超额后仍可提醒', () {
    final now = DateTime(2024, 2, 27, 8);
    final base = _input(1, 1);
    for (final period in PeriodType.values) {
      final key = cycleKeyFor(period, now);
      for (final type in HabitType.values) {
        for (var n = 0; n <= 3; n++) {
          final input = ActiveReminder(
            habit: base.habit.copyWith(period: period, type: type, target: 2),
            reminder: base.reminder,
            events: List.filled(
              n,
              HabitEvent(habitId: 1, cycleKey: key, occurredAtEpochMillis: 0),
            ),
          );
          final plan = buildReminderPlan(inputs: [input], localNow: now);
          final skip = type == HabitType.goal && n >= 2;
          expect(plan.map((p) => p.scheduledAt), [
            for (var d = 27; d < 57; d++)
              if (!skip || cycleKeyFor(period, DateTime(2024, 2, d)) != key)
                DateTime(2024, 2, d, 9),
          ]);
        }
      }
    }
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    final ios = platform == TargetPlatform.iOS;
    test('$platform 查询失败保留旧计划，调度第 k 项失败时限制丢失量，重试收敛', () async {
      const plugin = MethodChannel('dexterous.com/flutter/local_notifications'),
          system = MethodChannel('xingzhi/system');
      final bus =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      debugDefaultTargetPlatformOverride = platform;
      if (ios) {
        IOSFlutterLocalNotificationsPlugin.registerWith();
      } else {
        AndroidFlutterLocalNotificationsPlugin.registerWith();
      }
      addTearDown(() {
        debugDefaultTargetPlatformOverride = null;
        bus.setMockMethodCallHandler(plugin, null);
        bus.setMockMethodCallHandler(system, null);
      });
      final service = LocalNotificationService();
      final pending = <int, String>{};
      String? failure;
      var reject = 0, attempt = 0;
      final modes = <String>[];
      bus.setMockMethodCallHandler(
        system,
        (call) async => call.method == 'getTimeZone'
            ? (failure == 'zone' ? 'Unknown/X' : 'Asia/Shanghai')
            : true,
      );
      bus.setMockMethodCallHandler(plugin, (call) async {
        if (call.method == failure) throw PlatformException(code: 'probe');
        switch (call.method) {
          case 'initialize':
          case 'areNotificationsEnabled':
            return true;
          case 'createNotificationChannel':
            expect(ios, isFalse);
            return null;
          case 'checkPermissions':
            return {'isEnabled': true, 'isAlertEnabled': true};
          case 'getActiveNotifications':
            return [];
          case 'pendingNotificationRequests':
            return [
              for (final e in pending.entries)
                {'id': e.key, 'payload': e.value},
            ];
          case 'cancel':
            pending.remove(
              call.arguments is Map ? call.arguments['id'] : call.arguments,
            );
            return null;
          case 'zonedSchedule':
            if (!ios) {
              modes.add(call.arguments['platformSpecifics']['scheduleMode']);
            }
            if (++attempt == reject) {
              throw PlatformException(code: failure ?? 'schedule_failed');
            }
            pending[call.arguments['id']] = call.arguments['payload'];
            return null;
          default:
            throw MissingPluginException(call.method);
        }
      });
      Future<void> sync() => service.sync(activeReminders: [_input(1, 1)]);
      for (final foreign in [0, 7, 53, 63]) {
        for (final k in {1, min(5, 64 - foreign), min(20, 64 - foreign)}) {
          pending
            ..clear()
            ..addAll({
              for (var i = 0; i < 64; i++)
                i: i < foreign ? 'other' : 'habit_reminder',
            });
          final original = {...pending};
          for (failure in [
            'zone',
            ios ? 'checkPermissions' : 'areNotificationsEnabled',
          ]) {
            await expectLater(sync(), throwsA(isA<PlatformException>()));
            expect(pending, original);
          }
          failure = null;
          attempt = 0;
          reject = k;
          await expectLater(sync(), throwsA(isA<PlatformException>()));
          expect(
            pending.values.where((p) => p == 'habit_reminder'),
            hasLength(64 - foreign - (ios ? k : 0)),
          );
          reject = 0;
          await sync();
          expect(pending.values, isNot(contains('habit_reminder')));
          expect(
            pending.values,
            contains(startsWith(reminderPlanPayloadPrefix)),
          );
          expect(pending.values.where((p) => p == 'other'), hasLength(foreign));
          if (ios) expect(pending.length, lessThanOrEqualTo(64));
        }
      }
      if (!ios) {
        failure = 'exact_alarms_not_permitted';
        for (final k in [1, 3, 20]) {
          modes.clear();
          reject = k;
          attempt = 0;
          await sync();
          expect(modes.take(k), everyElement('exactAllowWhileIdle'));
          expect(modes.skip(k), isNotEmpty);
          expect(modes.skip(k), everyElement('inexactAllowWhileIdle'));
        }
      }
    });
  }
}
