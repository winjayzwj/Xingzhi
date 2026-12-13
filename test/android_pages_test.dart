import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingzhi/android/common.dart';
import 'package:xingzhi/android/habits.dart';
import 'package:xingzhi/android/planner.dart';
import 'package:xingzhi/android/lunar_picker.dart';
import 'package:xingzhi/android/profile.dart';
import 'package:xingzhi/android/stats.dart';
import 'package:xingzhi/app/app_state.dart';
import 'package:xingzhi/domain/cycle.dart';
import 'package:xingzhi/domain/models.dart';

import 'silent_notifications.dart';

// A warm tab must not enumerate either full history. Count scans, not elapsed time.
class _HistoryProbe<E> extends UnmodifiableListView<E> {
  _HistoryProbe(super.source);
  int scans = 0;

  @override
  Iterator<E> get iterator {
    scans++;
    return super.iterator;
  }
}

AppState _fixture() {
  final state = AppState(notifications: SilentNotifications());
  addTearDown(state.dispose);
  final now = DateTime.now();
  final today = dateKeyLocal(now);
  final created = windowStartFor(now, 35).millisecondsSinceEpoch;
  state.isLoading = false;
  state.habits = [
    Habit(
      id: 1,
      name: '阅读 20 分钟',
      type: HabitType.goal,
      period: PeriodType.daily,
      target: 2,
      createdAt: created,
      updatedAt: created,
    ),
    Habit(
      id: 2,
      name: '每周少刷短视频，留点时间给自己和家人',
      type: HabitType.quota,
      period: PeriodType.weekly,
      target: 3,
      createdAt: created,
      updatedAt: created,
    ),
  ];
  state.events = [
    HabitEvent(
      id: 1,
      habitId: 1,
      occurredAtEpochMillis: now.millisecondsSinceEpoch,
      cycleKey: today,
      localDate: today,
      note: '读完第一章',
    ),
  ];
  state.planner['dates'] = [
    <String, dynamic>{
      'id': 'date',
      'title': '期末考试',
      'date': today,
      'pinned': true,
      'remind': false,
    },
  ];
  state.planner['sessions'] = [
    for (final mode in ['quick', 'break'])
      <String, dynamic>{
        'id': mode,
        'mode': mode,
        'seconds': 300,
        'localDate': today,
        'endedAt': now.millisecondsSinceEpoch,
        'habitId': mode == 'quick' ? 1 : null,
        'goalMinutes': 0,
        'recorded': mode == 'quick',
      },
  ];
  return state;
}

Future<void> _mount(WidgetTester tester, Widget page, double scale) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 568);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      theme: bambooTheme(Brightness.light),
      darkTheme: bambooTheme(Brightness.dark),
      themeMode: scale > 1 ? ThemeMode.dark : ThemeMode.light,
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(body: page),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Future<void> _reach(WidgetTester tester, Finder target) async {
  if (target.hitTestable().evaluate().isNotEmpty) return;
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      target,
      220,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label);
  await _reach(tester, target);
  await tester.tap(target);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  testWidgets('属性：统计页复用未变的整页快照，按流水、习惯、专注和窗口更新', (t) async {
    final state = _fixture();
    final goal = state.habits.first, event = state.events.single;
    final session = state.planner['sessions'].first as Map<String, dynamic>;
    final today = DateTime.fromMillisecondsSinceEpoch(
      event.occurredAtEpochMillis,
    );
    final earlier = dateKeyLocal(windowStartFor(today, 8));
    final yesterday = dateKeyLocal(windowStartFor(today, 2));
    await t.binding.setSurfaceSize(const Size(620, 2400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    Future<void> reopen() async {
      // As in the tab shell, replace only the body, preserving the route.
      await t.pumpWidget(const MaterialApp(home: Scaffold()));
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(body: StatsPage(state: state)),
        ),
      );
      await t.pumpAndSettle();
    }

    state.habits = [goal];
    final events = _HistoryProbe([event]);
    final sessions = _HistoryProbe([session]);
    state.events = events;
    state.planner['sessions'] = sessions;
    await reopen();
    expect(events.scans, isPositive);
    expect(sessions.scans, isPositive);
    final cold = (events.scans, sessions.scans);
    await reopen();
    expect((events.scans, sessions.scans), cold);
    expect(find.textContaining(event.note), findsOneWidget);
    state.events = [event.copyWith(note: '换了备注')];
    await reopen();
    expect(find.textContaining('换了备注'), findsOneWidget);
    expect(find.textContaining(event.note), findsNothing);
    state.events = [
      ...state.events,
      event.copyWith(id: 2, localDate: yesterday, cycleKey: yesterday),
      event.copyWith(id: 3, localDate: earlier, cycleKey: earlier),
    ];
    await reopen();
    expect(find.textContaining('记录 2 次 · 达成 0 / 6'), findsOneWidget);
    state.habits = [goal.copyWith(name: '新书', target: 1)];
    await reopen();
    expect(find.text('新书'), findsNWidgets(2));
    expect(find.textContaining('记录 2 次 · 达成 1 / 6'), findsOneWidget);
    state.planner['sessions'] = [
      session,
      {...session, 'id': 'second', 'recorded': false},
      {...session, 'id': 'old', 'localDate': earlier},
    ];
    await reopen();
    expect(find.text('2 轮 · 自动打卡 1 次'), findsOneWidget);
    for (final days in [30, 7, 365, 90, 7]) {
      await _tap(t, '$days 天');
      await reopen();
      final count = days == 7 ? 2 : 3;
      expect(
        find.textContaining('记录 $count 次 · 达成 ${count - 1} /'),
        findsOneWidget,
      );
      expect(find.text('$count 轮 · 自动打卡 ${count - 1} 次'), findsOneWidget);
      expect(find.text('${count * 5} 分钟'), findsOneWidget);
      expect(
        find.textContaining('${dateKeyLocal(windowStartFor(today, days))} 至'),
        findsOneWidget,
      );
    }
    await _tap(t, '日历');
    await reopen();
    expect(find.byTooltip('上个月'), findsOneWidget);
  });

  for (final scale in [1.0, 1.5]) {
    group('Android 320×568 字号 $scale', () {
      testWidgets('统计周期、日历、专注与记录明细', (tester) async {
        await _mount(tester, StatsPage(state: _fixture()), scale);
        expect(find.text('养成达成率'), findsOneWidget);
        await _tap(tester, '30 天');
        final start = dateKeyLocal(windowStartFor(DateTime.now(), 30));
        expect(find.textContaining('$start 至'), findsOneWidget);
        await _tap(tester, '365 天');
        await _tap(tester, '自定义');
        expect(find.byType(LunarDatePickerDialog), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await _tap(tester, '日历');
        expect(find.byTooltip('上个月'), findsOneWidget);
        await _tap(tester, '曲线');
        await tester.ensureVisible(find.bySemanticsLabel('每日记录趋势'));
        await tester.pumpAndSettle();
        tester.semantics.decrease(find.semantics.byLabel('每日记录趋势'));
        await tester.pumpAndSettle();
        expect(
          find.text(dateKeyLocal(windowStartFor(DateTime.now(), 2))),
          findsOneWidget,
        );
        tester.semantics.increase(find.semantics.byLabel('每日记录趋势'));
        await tester.pumpAndSettle();
        await _reach(tester, find.textContaining('读完第一章'));
        await _reach(tester, find.text('1 轮 · 自动打卡 1 次'));
        await _reach(tester, find.text('逐习惯摘要'));
      });

      testWidgets('专注时长切换、关联习惯及休息过滤', (tester) async {
        await _mount(tester, FocusPage(state: _fixture()), scale);
        expect(find.text('今天 · 5 分钟'), findsOneWidget);
        await _tap(tester, '番茄钟');
        expect(find.text('25:00'), findsOneWidget);
        await _tap(tester, '自定义');
        await _reach(tester, find.byType(TextFormField));
        await tester.enterText(find.byType(TextFormField), '19');
        await tester.pumpAndSettle();
        expect(find.text('19:00'), findsOneWidget);
        await _tap(tester, '仅计时');
        await tester.tap(find.text('阅读 20 分钟').last);
        await tester.pumpAndSettle();
        await _reach(tester, find.text('累计时长打卡'));
        await _reach(tester, find.text('今日专注 · 1 轮'));
      });

      testWidgets('倒数日根据本地日期展示、选择日期后可取消', (tester) async {
        final state = _fixture();
        await _mount(
          tester,
          ListView(children: [DatePanel(state: state)]),
          scale,
        );
        expect(find.text('就在今天'), findsOneWidget);
        await _tap(tester, '期末考试');
        await _tap(tester, dateKeyLocal(DateTime.now()));
        expect(find.byType(LunarDatePickerDialog), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await _tap(tester, '取消');
        expect(find.text('编辑倒数日'), findsNothing);
        expect(state.planner['dates'], hasLength(1));
      });

      testWidgets('倒数日显示完整农历、节气与假期名', (tester) async {
        final state = _fixture();
        state.planner['dates'].first['date'] = '2026-02-18';
        await _mount(
          tester,
          ListView(children: [DatePanel(state: state)]),
          scale,
        );
        expect(find.textContaining('农历 正月初二 · 雨水 · 春节假期'), findsOneWidget);
      });

      testWidgets('新建习惯切换克制周期与固定阈值', (tester) async {
        final state = _fixture();
        await _mount(
          tester,
          Builder(
            builder: (context) => TextButton(
              onPressed: () => editHabit(context, state),
              child: const Text('打开编辑器'),
            ),
          ),
          scale,
        );
        await _tap(tester, '打开编辑器');
        await _tap(tester, '克制');
        await _tap(tester, '少点外卖');
        await _tap(tester, '每天');
        expect(find.byTooltip('星期一'), findsOneWidget);
        await _tap(tester, '每周');
        expect(find.byTooltip('星期一'), findsNothing);
        await _tap(tester, '固定提醒阈值');
        expect(find.text('剩余几次时提醒'), findsOneWidget);
        await _reach(tester, find.text('创建习惯'));
      });

      testWidgets('数据与备份三个入口无副标题、完整单行且可点击', (tester) async {
        await _mount(tester, ProfilePage(state: _fixture()), scale);
        for (final label in ['导出 JSON 备份', '导出 CSV 表格', '恢复备份']) {
          final title = find.text(label);
          await _reach(tester, title);
          final tile = tester.widget<ListTile>(
            find.widgetWithText(ListTile, label),
          );
          expect(tile.subtitle, isNull);
          expect(tile.onTap, isNotNull);
          expect(title.hitTestable(), findsOneWidget);
          final text = tester.renderObject<RenderParagraph>(title);
          expect(text.didExceedMaxLines, isFalse);
          expect(
            text.getMaxIntrinsicWidth(double.infinity),
            lessThanOrEqualTo(text.size.width),
          );
        }
        expect(find.textContaining('数据保存在本机'), findsNothing);
      });

      testWidgets('个人页习惯管理、详情及通知授权状态', (tester) async {
        final state = _fixture();
        await _mount(tester, ProfilePage(state: state), scale);
        await _tap(tester, '习惯管理');
        await _tap(tester, '阅读 20 分钟');
        expect(find.text('习惯详情'), findsOneWidget);
        await _reach(tester, find.text('读完第一章'));
        for (var n = 0; n < 2; n++) {
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
        }
        await _tap(tester, '开启通知');
        expect(state.notificationCapability, PermissionCapability.available);
        expect(find.textContaining('已开启通知'), findsOneWidget);
        await _reach(tester, find.text('恢复备份'));
      });
    });
  }
}
