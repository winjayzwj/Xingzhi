import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:xingzhi/core/theme/habit_colors.dart';
import 'package:xingzhi/core/theme/xingzhi_tokens.dart';
import 'package:xingzhi/core/widgets/habit_card.dart';
import 'package:xingzhi/core/widgets/xz_navigation.dart';
import 'package:xingzhi/core/widgets/xz_time_picker.dart';
import 'package:xingzhi/domain/cycle.dart';
import 'package:xingzhi/domain/habit_rules.dart';
import 'package:xingzhi/domain/models.dart';
import 'package:xingzhi/domain/reminder_rules.dart';
import 'package:xingzhi/domain/stats_rules.dart';

void main() {
  final createdAt = DateTime(2026, 8, 1).millisecondsSinceEpoch;

  Habit habit({
    HabitType type = HabitType.goal,
    int target = 3,
    PeriodType period = PeriodType.daily,
    ThresholdMode thresholdMode = ThresholdMode.auto,
    int? fixedThreshold,
    String colorToken = 'blue',
  }) => Habit(
    id: 1,
    name: '测试习惯',
    type: type,
    period: period,
    target: target,
    colorToken: colorToken,
    thresholdMode: thresholdMode,
    fixedThreshold: fixedThreshold,
    createdAt: createdAt,
    updatedAt: createdAt,
  );

  test('周期键使用本地自然日与周一周起始', () {
    expect(cycleKeyFor(PeriodType.daily, DateTime(2026, 9, 1)), '2026-09-01');
    expect(cycleKeyFor(PeriodType.weekly, DateTime(2026, 9, 6)), '2026-W36');
    expect(cycleKeyFor(PeriodType.monthly, DateTime(2026, 9, 1)), '2026-09');
    expect(cycleKeyFor(PeriodType.once, DateTime(2026, 9, 1)), 'once');
  });

  test('目标完成后禁止继续记录，律己允许超额', () {
    final now = DateTime(2026, 9, 1);
    final goal = habit();
    final events = [
      for (var i = 0; i < 3; i++)
        HabitEvent(
          habitId: 1,
          occurredAtEpochMillis: now.millisecondsSinceEpoch + i,
          cycleKey: '2026-09-01',
        ),
    ];
    expect(allowsRecord(currentStateFor(goal, events, now)), isFalse);

    final quota = habit(type: HabitType.quota, target: 1);
    final quotaState = currentStateFor(quota, [
      ...events,
      HabitEvent(
        habitId: 1,
        occurredAtEpochMillis: now.millisecondsSinceEpoch + 4,
        cycleKey: '2026-09-01',
      ),
    ], now);
    expect(quotaState.remaining, -3);
    expect(quotaState.quotaStatus, QuotaStatus.over);
    expect(allowsRecord(quotaState), isTrue);
  });

  test('自动阈值为额度的 20% 向上取整，且只在跨入时预警', () {
    final quota = habit(type: HabitType.quota, target: 6);
    expect(automaticThreshold(6), 2);
    expect(
      shouldWarnOnRecord(
        habit: quota,
        events: [
          HabitEvent(
            habitId: 1,
            occurredAtEpochMillis: 1,
            cycleKey: '2026-09-01',
          ),
          HabitEvent(
            habitId: 1,
            occurredAtEpochMillis: 2,
            cycleKey: '2026-09-01',
          ),
          HabitEvent(
            habitId: 1,
            occurredAtEpochMillis: 3,
            cycleKey: '2026-09-01',
          ),
        ],
        cycleKey: '2026-09-01',
      ),
      isTrue,
    );
    expect(
      shouldWarnOnRecord(
        habit: quota.copyWith(lastWarnedCycleKey: '2026-09-01'),
        events: const [],
        cycleKey: '2026-09-01',
      ),
      isFalse,
    );
  });

  test('新增页提供八种指定标识色', () {
    expect(habitColorOptions.map((item) => item.value).toList(), const [
      0xFFAFC3A8,
      0xFFA6D3F2,
      0xFFF7D78C,
      0xFFE7EEFB,
      0xFF2B98BA,
      0xFFFFD46A,
      0xFFF8763F,
      0xFF97D4E7,
    ]);
  });

  test('三联时间选择正确转换上午下午与分钟', () {
    expect(minuteOfDayFrom12Hour(isPm: false, hour: 12, minute: 5), 5);
    expect(
      minuteOfDayFrom12Hour(isPm: true, hour: 12, minute: 30),
      12 * 60 + 30,
    );
    expect(
      minuteOfDayFrom12Hour(isPm: true, hour: 3, minute: 45),
      15 * 60 + 45,
    );
    expect(
      splitMinuteOfDay(23 * 60 + 8),
      const ReminderClockValue(isPm: true, hour: 11, minute: 8),
    );
  });

  test('提醒时间会过滤非法值、去重并排序', () {
    expect(normalizeReminderMinutes([600, -1, 60, 600, 1440]), [60, 600]);
  });

  test('统计规则计算连续达成天数与七日记录趋势', () {
    final habit = Habit(
      id: 7,
      name: '每日阅读',
      type: HabitType.goal,
      period: PeriodType.daily,
      target: 1,
      createdAt: DateTime(2026, 9, 1).millisecondsSinceEpoch,
      updatedAt: DateTime(2026, 9, 1).millisecondsSinceEpoch,
    );
    final days = [
      DateTime(2026, 9, 12),
      DateTime(2026, 9, 13),
      DateTime(2026, 9, 14),
    ];
    final events = [
      for (final day in days)
        HabitEvent(
          habitId: 7,
          occurredAtEpochMillis: day.millisecondsSinceEpoch,
          cycleKey: dateKeyLocal(day),
        ),
    ];
    expect(
      currentGoalStreak(habits: [habit], events: events, localNow: days.last),
      3,
    );
    expect(dailyRecordTrend(events, DateTime(2026, 9, 14), days: 7), [
      0,
      0,
      0,
      0,
      1,
      1,
      1,
    ]);
  });

  testWidgets('未完成目标同时显示灰色勾选标识和记录按钮', (tester) async {
    final goal = habit(target: 3);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: HabitCard(
            state: currentStateFor(goal, const [], DateTime(2026, 9, 1)),
            onRecord: () {},
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.check_rounded), findsNWidgets(2));
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Icon &&
            widget.icon == Icons.check_rounded &&
            widget.color == XingzhiTokens.light().secondaryText,
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Icon &&
            widget.icon == Icons.check_rounded &&
            widget.color == Colors.white,
      ),
      findsOneWidget,
    );
  });

  testWidgets('标识色应用于子项背景而不是字体', (tester) async {
    final goal = habit(colorToken: 'sky');
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: HabitCard(
            state: currentStateFor(goal, const [], DateTime(2026, 9, 1)),
            onRecord: () {},
          ),
        ),
      ),
    );

    expect(
      find.byWidgetPredicate((widget) {
        if (widget is! Container || widget.decoration is! BoxDecoration) {
          return false;
        }
        return (widget.decoration! as BoxDecoration).color ==
            habitColorForToken('sky');
      }),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text && widget.style?.color == habitColorForToken('sky'),
      ),
      findsNothing,
    );
  });

  testWidgets('已完成目标不可编辑并提供撤销按钮', (tester) async {
    var editCount = 0;
    var undoCount = 0;
    final goal = habit(target: 1);
    final event = HabitEvent(
      habitId: 1,
      occurredAtEpochMillis: DateTime(2026, 9, 1).millisecondsSinceEpoch,
      cycleKey: '2026-09-01',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: HabitCard(
            state: currentStateFor(goal, [event], DateTime(2026, 9, 1)),
            onRecord: () => undoCount++,
            onTap: () => editCount++,
          ),
        ),
      ),
    );

    await tester.tap(find.text('测试习惯'));
    expect(editCount, 0);
    expect(
      tester.widget<Text>(find.text('测试习惯')).style?.color,
      XingzhiTokens.light().secondaryText,
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Material &&
            widget.color == XingzhiTokens.light().secondaryText,
      ),
      findsOneWidget,
    );
    await tester.tap(find.byIcon(Icons.undo_rounded));
    expect(undoCount, 1);
  });

  testWidgets('律己临界时只有红色边框，额度归零后整体置灰', (tester) async {
    final quota = habit(
      type: HabitType.quota,
      target: 3,
      thresholdMode: ThresholdMode.fixed,
      fixedThreshold: 1,
    );
    final now = DateTime(2026, 9, 1);
    HabitEvent event(int index) => HabitEvent(
      habitId: 1,
      occurredAtEpochMillis: now.millisecondsSinceEpoch + index,
      cycleKey: '2026-09-01',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: HabitCard(
            state: currentStateFor(quota, [event(1), event(2)], now),
            onRecord: () {},
          ),
        ),
      ),
    );

    expect(
      find.byWidgetPredicate((widget) {
        if (widget is! Container || widget.decoration is! BoxDecoration) {
          return false;
        }
        final decoration = widget.decoration! as BoxDecoration;
        return decoration.border ==
            Border.all(color: XingzhiTokens.light().danger, width: 1.5);
      }),
      findsOneWidget,
    );
    expect(
      tester.widget<Text>(find.text('测试习惯')).style?.color,
      XingzhiTokens.light().primaryText,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: HabitCard(
            state: currentStateFor(quota, [event(1), event(2), event(3)], now),
            onRecord: () {},
          ),
        ),
      ),
    );

    expect(
      tester.widget<Text>(find.text('测试习惯')).style?.color,
      XingzhiTokens.light().secondaryText,
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Material &&
            widget.color == XingzhiTokens.light().secondaryText,
      ),
      findsOneWidget,
    );
  });

  testWidgets('新增按钮使用主题蓝色', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(body: XzFab(onPressed: () {})),
      ),
    );

    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Material && widget.color == XingzhiTokens.light().brand,
      ),
      findsOneWidget,
    );
  });

  testWidgets('新增按钮按下时提供缩放反馈', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(body: XzFab(onPressed: () {})),
      ),
    );

    expect(find.byType(AnimatedScale), findsOneWidget);
  });

  testWidgets('提醒时间使用上午下午、小时、分钟三联滚轮', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                showXzTimePicker(context, initialMinuteOfDay: 9 * 60),
            child: const Text('选择时间'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('选择时间'));
    await tester.pumpAndSettle();

    expect(find.byType(CupertinoPicker), findsNWidgets(3));
    expect(find.text('上午'), findsOneWidget);
    expect(find.text('9 时'), findsOneWidget);
    expect(find.text('00 分'), findsOneWidget);
  });
}
