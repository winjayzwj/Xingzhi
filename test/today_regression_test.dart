import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingzhi/android/today.dart';
import 'package:xingzhi/app/app_state.dart';
import 'package:xingzhi/domain/cycle.dart';
import 'package:xingzhi/domain/models.dart';

import 'silent_notifications.dart';

class _History extends AppState {
  _History() : super(notifications: SilentNotifications());

  @override
  Future<void> deleteHistoryEvent(HabitEvent event) async {
    events = events.where((e) => e.id != event.id).toList();
    notifyListeners();
  }
}

void main() {
  final today = dateOnly(DateTime.now());
  DateTime ago(int n) => DateTime(today.year, today.month, today.day - n);
  final created = ago(10).millisecondsSinceEpoch;
  Habit goal(int id, PeriodType period) => Habit(
    id: id,
    name: '阅读$id',
    type: HabitType.goal,
    period: period,
    target: 1,
    createdAt: created,
    updatedAt: created,
  );
  HabitEvent event(int id, Habit habit, DateTime day) => HabitEvent(
    id: id,
    habitId: habit.id!,
    occurredAtEpochMillis: day.millisecondsSinceEpoch,
    cycleKey: cycleKeyFor(habit.period, day),
    localDate: dateKeyLocal(day),
    note: '备注$id',
  );
  Finder date(DateTime d, {int? completed}) => find.bySemanticsLabel(
    RegExp('^${d.month}月${d.day}日，.*完成 ${completed ?? "[0-9]+"} 项'),
  );
  Future<void> tap(WidgetTester t, Finder target) async {
    await t.tap(target);
    await t.pumpAndSettle();
  }

  Future<void> mount(WidgetTester t, AppState state) async {
    addTearDown(state.dispose);
    await t.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: state,
            builder: (_, _) => TodayPage(state: state),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  for (final period in PeriodType.values) {
    testWidgets('属性：$period 撤销只移除所选日此习惯同周期中最新的一条', (t) async {
      final h = goal(1, period).copyWith(target: 4);
      final boundary =
          period == PeriodType.weekly && today.weekday == 1 ||
          period == PeriodType.monthly && today.day == 1;
      final later = boundary ? ago(1) : today;
      final day = ago(boundary ? 2 : 1);
      final other = goal(2, period);
      final old = period == PeriodType.daily ? 'once' : dateKeyLocal(day);
      // IDs 1 and 2 tie. ID 7 arrived last but has an earlier timestamp.
      final events = [
        event(1, h, day),
        event(2, h, day),
        event(3, h, later),
        event(4, h, day).copyWith(cycleKey: old),
        event(5, other, day),
        event(
          7,
          h,
          day,
        ).copyWith(occurredAtEpochMillis: day.millisecondsSinceEpoch - 1),
      ]..shuffle(Random(31415 + period.index));
      final state = _History()
        ..habits = [h, other]
        ..events = events;
      await mount(t, state);
      await tap(t, date(day));
      final remaining = [...events];
      for (final id in [2, 1, 7]) {
        await tap(t, find.byTooltip('更多操作 阅读1'));
        await tap(t, find.text('撤销最近一次'));
        remaining.removeWhere((e) => e.id == id);
        expect(state.events.map((e) => e.note), remaining.map((e) => e.note));
      }
      await tap(t, find.byTooltip('更多操作 阅读1'));
      expect(find.text('撤销最近一次'), findsNothing);
    });
  }

  testWidgets('属性：七日条只统计当日已达标的每日养成，无今日记录不可撤销', (t) async {
    final habits = [for (final p in PeriodType.values) goal(p.index + 1, p)];
    final daily = habits.first.copyWith(target: 2);
    final quota = goal(5, PeriodType.daily).copyWith(type: HabitType.quota);
    final state = _History()
      ..habits = [daily, ...habits.skip(1), quota]
      ..events = [
        for (final h in habits.skip(1))
          event(h.id!, h, h.period == PeriodType.once ? ago(1) : today),
        for (var i = 0; i < 7; i++) ...[
          event(10 + i, quota, ago(i)),
          for (var n = 0; n < (i.isEven ? 2 : 1); n++)
            event(20 + 2 * i + n, daily, ago(i)),
        ],
      ];
    await mount(t, state);
    for (var i = 0; i < 7; i++) {
      expect(date(ago(i), completed: i.isEven ? 1 : 0), findsOneWidget);
    }
    await tap(t, find.byTooltip('更多操作 阅读4'));
    expect(find.text('撤销最近一次'), findsNothing);
  });

  testWidgets('属性：昨日和今日达标状态的四种组合均按今日判断编辑资格', (t) async {
    final habits = [for (var i = 1; i <= 4; i++) goal(i, PeriodType.daily)];
    final state = _History()
      ..habits = habits
      ..events = [
        for (final (i, h) in habits.indexed)
          for (var d = 0; d < 2; d++)
            if (i & (1 << d) != 0) event(i * 2 + d, h, ago(d)),
      ];
    await mount(t, state);
    await tap(t, date(ago(1)));
    for (final (i, h) in habits.indexed) {
      await tap(t, find.byTooltip('更多操作 ${h.name}'));
      expect(find.text('编辑'), i.isEven ? findsOneWidget : findsNothing);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
    }
  });
}
