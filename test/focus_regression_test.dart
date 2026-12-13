import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingzhi/android/common.dart';
import 'package:xingzhi/android/planner.dart';
import 'package:xingzhi/app/app_state.dart';
import 'package:xingzhi/domain/cycle.dart';
import 'package:xingzhi/domain/models.dart';

import 'silent_notifications.dart';

void main() {
  const habit = Habit(
    id: 1,
    name: '阅读',
    type: HabitType.goal,
    period: PeriodType.daily,
    target: 1,
    createdAt: 0,
    updatedAt: 0,
  );
  final today = dateOnly(DateTime.now());
  DateTime hour(int h) => DateTime(today.year, today.month, today.day, h);
  late AppState state;
  setUp(() => state = AppState(notifications: SilentNotifications()));
  tearDown(() => state.dispose());

  Future<void> show(WidgetTester t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(420, 1200);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: bambooTheme(Brightness.light),
        home: Scaffold(body: FocusPage(state: state)),
      ),
    );
    await t.pumpAndSettle();
  }

  Map<String, dynamic> round(int h, String mode) => {
    'mode': mode,
    'localDate': dateKeyLocal(hour(h)),
    'endedAt': hour(h).millisecondsSinceEpoch,
    'seconds': mode == 'pomodoro' ? 1500 : 300,
    'recorded': false,
    'habitId': mode == 'break' ? null : 1,
  };

  void timer(DateTime end, int goal) {
    state.planner['timer'] = <String, dynamic>{
      'mode': goal == 0 ? 'quick' : 'custom',
      'habitId': 1,
      'goalMinutes': goal,
      'duration': goal == 0 ? 300 : 86400,
      'endsAt': end.millisecondsSinceEpoch,
    };
  }

  testWidgets('属性：归档、克制和已手动达标任一成立都不承诺自动打卡', (t) async {
    timer(DateTime.now().add(const Duration(minutes: 5)), 0);
    for (var mask = 0; mask < 8; mask++) {
      state.habits = [
        habit.copyWith(
          period: PeriodType.once,
          archivedAt: mask & 1 == 0 ? null : today.millisecondsSinceEpoch,
          type: mask & 2 == 0 ? HabitType.goal : HabitType.quota,
        ),
      ];
      state.events = [
        if (mask & 4 != 0)
          HabitEvent(
            habitId: 1,
            cycleKey: 'once',
            occurredAtEpochMillis: today.millisecondsSinceEpoch,
          ),
      ];
      await show(t);
      expect(
        find.textContaining('本轮只记录专注时长'),
        mask == 0 ? findsNothing : findsOneWidget,
      );
      expect(
        find.textContaining('自动打卡'),
        mask == 0 ? findsOneWidget : findsNothing,
      );
    }
  });

  testWidgets('属性：午夜前后按结束日的计划和累计时长提示，今日总时长不变', (t) async {
    state.planner['sessions'] = [round(0, 'quick')];
    final tomorrow = hour(24);
    for (final offset in [-1, 0, 1]) {
      timer(tomorrow.add(Duration(milliseconds: offset)), 20);
      for (final weekday in [today.weekday, tomorrow.weekday]) {
        state.habits = [
          habit.copyWith(weekdays: [weekday]),
        ];
        await show(t);
        expect(find.text('今天 · 5 分钟'), findsOneWidget);
        final planned = weekday == (offset < 0 ? today : tomorrow).weekday;
        final hint = planned
            ? '已累计 ${offset < 0 ? 5 : 0} 分钟，满 20 分钟自动打卡'
            : '本轮只记录专注时长';
        expect(find.textContaining(hint), findsOneWidget);
      }
    }
  });

  testWidgets('属性：恢复旧备份的排列不影响明细顺序、总时长和番茄钟休息入口', (t) async {
    for (final rested in [false, true]) {
      final items = [
        if (rested) round(13, 'break'),
        round(12, 'pomodoro'),
        round(9, 'quick'),
        round(-1, 'quick'),
      ];
      for (var i = 0; i < items.length; i++) {
        final rows = [...items.skip(i), ...items.take(i)];
        state.planner['sessions'] = rows;
        await show(t);
        expect(find.text('休息 5 分钟'), rested ? findsNothing : findsOneWidget);
        expect(
          t.getTopLeft(find.text('12:00')).dy,
          lessThan(t.getTopLeft(find.text('09:00')).dy),
        );
        expect(find.text('今天 · 30 分钟'), findsOneWidget);
        expect(rows.first, same(items[i]));
      }
    }
  });
}
