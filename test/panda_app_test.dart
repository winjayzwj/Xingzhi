import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingzhi/android/common.dart'
    show HabitLogo, habitMark, pandaColor;
import 'package:xingzhi/android/panda_app.dart';
import 'package:xingzhi/app/app_state.dart';
import 'package:xingzhi/domain/backup_rules.dart';
import 'package:xingzhi/domain/habit_templates.dart';
import 'package:xingzhi/domain/models.dart';

import 'silent_notifications.dart';

class _State extends AppState {
  _State() : super(notifications: SilentNotifications());
  @override
  Future<void> initialize() async {
    isLoading = false;
    preferences = const Preferences(selectedTab: AppTab.selfDiscipline);
    notifyListeners();
  }

  @override
  Future<void> selectTab(AppTab tab) async {
    preferences = preferences.copyWith(selectedTab: tab);
    notifyListeners();
  }

  @override
  Future<void> updatePlanner(PlannerRow request, {DateTime? localNow}) async {
    applyPlanner(
      planner,
      request,
      (localNow ?? DateTime.now()).millisecondsSinceEpoch,
    );
    notifyListeners();
  }

  @override
  Future<int> createHabit({
    required Habit habit,
    List<Reminder> newReminders = const [],
  }) async {
    habits = [habit.copyWith(id: 1)];
    notifyListeners();
    return 1;
  }
}

class _TabSaveFailure extends _State {
  @override
  Future<void> selectTab(AppTab tab) async {
    await super.selectTab(tab);
    throw StateError('disk full');
  }
}

void _expectDockInsets(WidgetTester tester) {
  final scaffold = find.byType(Scaffold);
  final screen = tester.getRect(scaffold);
  final context = tester.element(scaffold);
  final background = Theme.of(context).scaffoldBackgroundColor;
  final fade = find.byWidgetPredicate((widget) {
    if (widget is! DecoratedBox) return false;
    final decoration = widget.decoration;
    return widget.position == DecorationPosition.background &&
        decoration is BoxDecoration &&
        decoration.gradient?.colors.last == background;
  });
  final bounds = tester.getRect(fade);
  expect(bounds.bottom, screen.bottom);
  expect(bounds.width, screen.width);
  final safeBottom = screen.bottom - MediaQuery.paddingOf(context).bottom;
  for (final label in ['今日', '新建']) {
    final button = tester.getRect(find.byTooltip(label));
    expect(button.bottom, lessThanOrEqualTo(safeBottom));
    expect(bounds.top, lessThanOrEqualTo(button.top));
  }
}

Future<_State> _start(WidgetTester t, [_State? initial]) async {
  final state = initial ?? _State();
  addTearDown(state.dispose);
  await t.pumpWidget(PandaApp(state: state));
  await t.pumpAndSettle();
  return state;
}

void _screen(
  WidgetTester t,
  Size size, {
  double top = 0,
  double bottom = 0,
  double scale = 1,
}) {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  t.view.padding = FakeViewPadding(top: top, bottom: bottom);
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
}

void main() {
  const goal = Habit(
    id: 1,
    name: '阅读',
    type: HabitType.goal,
    period: PeriodType.daily,
    target: 1,
    createdAt: 0,
    updatedAt: 0,
  );

  testWidgets('习惯保留模板插图和自选标记色，自定义名称按内容或类型匹配', (t) async {
    for (final (name, type, id) in [
      for (final item in habitTemplates) (item.name, item.type, item.id),
      ('每天喝水', HabitType.goal, 'water'),
      ('冥想', HabitType.goal, 'meditation'),
      ('早餐', HabitType.goal, 'bread'),
      ('午餐', HabitType.goal, 'meal'),
      ('少熬夜', HabitType.quota, 'sleep'),
      ('练琴', HabitType.goal, 'piano'),
      ('做一点', HabitType.goal, 'goal'),
      ('少吃糖', HabitType.quota, 'quota'),
    ]) {
      final habit = goal.copyWith(
        name: name,
        type: type,
        colorToken: type == HabitType.goal ? 'wheat' : 'teal',
      );
      await t.pumpWidget(MaterialApp(home: Center(child: habitMark(habit))));
      final mark = t.widget<Image>(find.byType(Image));
      expect(mark.image, AssetImage('assets/android/actions/$id.png'));
      final swatch = find.byWidgetPredicate(
        (w) =>
            w is DecoratedBox &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).color ==
                pandaColor(habit.colorToken),
      );
      expect(swatch, findsOneWidget);
    }
  });

  testWidgets('三键导航的 320×568 首屏完整显示第一条习惯及打卡按钮', (t) async {
    _screen(t, const Size(320, 568), top: 32, bottom: 48);
    final now = DateTime.now().millisecondsSinceEpoch;
    await _start(
      t,
      _State()..habits = [goal.copyWith(createdAt: now, updatedAt: now)],
    );
    _expectDockInsets(t);
    final dock = t.getTopLeft(find.byTooltip('新建')).dy;
    final record = find.byTooltip('记录 阅读');
    expect(t.getBottomLeft(find.text('每日 · 0 / 1 次')).dy, lessThan(dock));
    expect(t.getBottomLeft(record).dy, lessThan(dock));
    expect(record.hitTestable(), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  final indicator = find.byKey(const ValueKey('panda-tab-indicator'));

  const tabs = {'今日': 'today', '专注': 'focus', '统计': 'stats', '我的': 'profile'};

  testWidgets('属性：任一切页保存失败，页面仍可用、可返回且无未捕获异常', (t) async {
    final state = await _start(t, _TabSaveFailure());
    for (final (label, tab) in [
      ('专注', AppTab.focus),
      ('统计', AppTab.stats),
      ('我的', AppTab.profile),
    ]) {
      await t.tap(find.byTooltip(label));
      await t.pumpAndSettle();
      expect(state.preferences.selectedTab, tab);
      expect(find.textContaining('未能记住当前页面'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('今日计划'), findsOneWidget);
      expect(t.takeException(), isNull);
    }
    await t.pumpWidget(const SizedBox());
  });

  for (final (width, inset) in [
    (266.0, 0.0),
    (280.0, 16.0),
    (297.0, 24.0),
    (300.0, 24.0),
    (320.0, 0.0),
    (411.0, 48.0),
  ]) {
    testWidgets('属性：${width}px 底栏图标、点按区、安全区和选中项逐页一致', (t) async {
      _screen(t, Size(width, 568), bottom: inset);
      await _start(t);
      _expectDockInsets(t);
      for (final label in [...tabs.keys, '新建']) {
        final button = find.byTooltip(label);
        expect(button.hitTestable(), findsOneWidget);
        final size = t.getSize(button);
        expect(
          size.shortestSide,
          greaterThanOrEqualTo(kMinInteractiveDimension),
        );
        expect(
          t.getSemantics(button),
          isSemantics(tooltip: label, hasTapAction: true, isImage: false),
        );
        if (tabs[label] case final id?) {
          final image = t.widget<Image>(
            find.descendant(of: button, matching: find.byType(Image)),
          );
          expect(image.image, AssetImage('assets/android/nav/$id.png'));
          expect(image.excludeFromSemantics, isTrue);
        }
      }
      for (final selected in tabs.keys) {
        final target = find.byTooltip(selected);
        await t.tap(target);
        await t.pumpAndSettle();
        expect(t.getCenter(indicator).dx, closeTo(t.getCenter(target).dx, .5));
        for (final label in tabs.keys) {
          expect(
            t.getSemantics(find.byTooltip(label)),
            isSemantics(hasSelectedState: true, isSelected: label == selected),
            reason: '当前页 $selected，检查 $label',
          );
        }
      }
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('常规屏幕个人页无需滚动就能点到恢复备份', (t) async {
    _screen(t, const Size(411, 914), top: 52, bottom: 48);
    await _start(t);
    await t.tap(find.byTooltip('我的'));
    await t.pumpAndSettle();
    expect(find.byType(HabitLogo), findsOneWidget);
    final restore = find.widgetWithText(ListTile, '恢复备份');
    expect(restore.hitTestable(), findsOneWidget);
    for (final label in ['导出 JSON 备份', '导出 CSV 表格', '恢复备份']) {
      final row = find.widgetWithText(ListTile, label);
      expect(t.getSize(row).height, 40);
      expect(row.hitTestable(), findsOneWidget);
    }
    expect(
      t.getBottomLeft(restore).dy,
      lessThan(t.getTopLeft(find.byTooltip('新建')).dy),
    );
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('拖动导航时滑块跟手，只在松手后切换页面', (t) async {
    final state = await _start(t);
    expect(find.textContaining('农历'), findsWidgets);
    final today = t.getCenter(find.byTooltip('今日'));
    final focus = t.getCenter(find.byTooltip('专注'));
    final finger = Offset.lerp(today, focus, .7)!;
    final drag = await t.startGesture(today);
    await drag.moveBy(const Offset(23, 0));
    await drag.moveTo(finger);
    await t.pump();
    expect(t.getCenter(indicator).dx, closeTo(finger.dx, .5));
    expect(find.text('今日计划'), findsOneWidget);
    await drag.up();
    await t.pumpAndSettle();
    expect(state.preferences.selectedTab, AppTab.focus);
    expect(find.text('开始专注'), findsOneWidget);
    expect(t.getCenter(indicator).dx, closeTo(focus.dx, .5));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('属性：不同帧反向点击后滑块连续且不越过目标', (t) async {
    final state = await _start(t);
    final target = find.byTooltip('专注');
    final end = t.getCenter(target).dx;
    double x() => t.getCenter(indicator).dx;
    for (final (delay, label) in [
      (64, '我的'),
      (40, '今日'),
      (80, '我的'),
      (112, '今日'),
    ]) {
      final far = find.byTooltip(label);
      final edge = t.getCenter(far).dx;
      await t.tap(far);
      await t.pump();
      await t.pump(Duration(milliseconds: delay));
      var gap = x() - end;
      expect(gap / (edge - end), inExclusiveRange(0, 1));
      await t.tap(target);
      await t.pump();
      expect(x(), closeTo(end + gap, .5));
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 16));
        final next = x() - end;
        expect(next.abs(), lessThanOrEqualTo(gap.abs() + .5));
        expect(next * (edge - end).sign, greaterThanOrEqualTo(-.5));
        gap = next;
      }
      await t.pumpAndSettle();
      expect(x(), closeTo(end, .5));
      expect(state.preferences.selectedTab, AppTab.focus);
    }
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('属性：减少动效时任意两个入口间的切换均首帧到位', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await _start(t);
    for (final from in tabs.keys) {
      for (final to in tabs.keys) {
        await t.tap(find.byTooltip(from));
        await t.pump();
        final target = find.byTooltip(to);
        await t.tap(target);
        await t.pump();
        expect(t.getCenter(indicator).dx, closeTo(t.getCenter(target).dx, .5));
        expect(find.text(to == '今日' ? '今日计划' : to), findsOneWidget);
      }
    }
    await t.pumpWidget(const SizedBox());
  });

  Future<void> tap(WidgetTester t, Finder target) async {
    if (target.hitTestable().evaluate().isEmpty) await t.ensureVisible(target);
    await t.tap(target);
    await t.pumpAndSettle();
  }

  final add = find.byTooltip('新建');
  testWidgets('快捷新建与模板各用独立图标，按钮保留文字且不重复播报图片', (t) async {
    _screen(t, const Size(400, 960));
    await _start(t);
    await tap(t, find.byTooltip('我的'));
    await tap(t, add);

    void expectAction(String label, String id) {
      final text = find.text(label);
      final button = find.ancestor(
        of: text,
        matching: find.byWidgetPredicate(
          (w) => w is ButtonStyleButton || w is ListTile,
        ),
      );
      final image = t.widget<Image>(
        find.descendant(of: button, matching: find.byType(Image)),
      );
      final provider = image.image;
      expect(
        provider is ResizeImage ? provider.imageProvider : provider,
        AssetImage('assets/android/actions/$id.png'),
      );
      expect(image.excludeFromSemantics, isTrue);
      final node = t.getSemantics(text);
      expect(node.label, contains(label));
      expect(node, isSemantics(hasTapAction: true, isImage: false));
    }

    expectAction('养成习惯', 'goal');
    expectAction('克制习惯', 'quota');
    expectAction('倒数日', 'date');
    expectAction('习惯模板', 'templates');
    expectAction('专注 5 分钟', 'quick');
    expectAction('番茄钟 25 分钟', 'pomodoro');
    await tap(t, find.text('习惯模板'));
    for (final template in habitTemplates) {
      expectAction(template.name, template.id);
    }
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('在我的页从模板创建克制习惯，也能添加倒数日', (t) async {
    final state = await _start(t);
    await tap(t, find.byTooltip('我的'));
    await tap(t, add);
    await tap(t, find.text('习惯模板'));
    await tap(t, find.text('少点外卖'));
    expect(state.habits, isEmpty);
    await tap(t, find.byTooltip('保存'));
    final habit = state.habits.single;
    expect(habit.name, '少点外卖');
    expect(habit.type, HabitType.quota);
    expect(habit.period, PeriodType.weekly);
    expect(habit.target, 2);
    await tap(t, add);
    await tap(t, find.text('倒数日'));
    await t.enterText(find.byType(TextFormField), '考试');
    await t.pumpAndSettle();
    await tap(t, find.text('保存'));
    expect(state.planner['dates'].single['title'], '考试');
    await t.pumpWidget(const SizedBox());
  });

  for (final (label, mode, seconds) in [
    ('专注 5 分钟', 'quick', 300),
    ('番茄钟 25 分钟', 'pomodoro', 1500),
  ]) {
    testWidgets('快捷新建$label，查看已有计时不重置或自动恢复', (t) async {
      final state = await _start(t);
      await tap(t, add);
      await tap(t, find.text(label));
      expect(state.preferences.selectedTab, AppTab.focus);
      final timer = state.planner['timer'];
      expect(timer['mode'], mode);
      expect(timer['duration'], seconds);
      expect(timer['habitId'], isNull);
      if (mode == 'quick') await tap(t, find.text('暂停'));
      final snapshot = Map.of(timer as PlannerRow);
      await tap(t, find.byTooltip('统计'));
      await tap(t, add);
      expect(find.text('专注 5 分钟'), findsNothing);
      expect(find.text('番茄钟 25 分钟'), findsNothing);
      await tap(t, find.text('查看计时'));
      expect(state.preferences.selectedTab, AppTab.focus);
      expect(state.planner['timer'], snapshot);
      await t.pumpWidget(const SizedBox());
    });
  }

  for (final scale in [1.0, 1.5]) {
    void smallScreen(WidgetTester t) =>
        _screen(t, const Size(320, 568), top: 24, bottom: 24, scale: scale);

    testWidgets('320px 快捷新建可取消，养成与克制分别预选 $scale', (t) async {
      smallScreen(t);
      final state = await _start(t);
      await tap(t, find.byTooltip('我的'));
      await tap(t, add);
      expect(find.text('快捷新建'), findsOneWidget);
      for (final name in [
        '养成习惯',
        '克制习惯',
        '倒数日',
        '习惯模板',
        '专注 5 分钟',
        '番茄钟 25 分钟',
      ]) {
        final option = find.text(name);
        if (scale > 1) await t.ensureVisible(option);
        expect(option.hitTestable(), findsOneWidget);
      }
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('快捷新建'), findsNothing);
      expect(state.preferences.selectedTab, AppTab.profile);
      expect(state.planner['timer'], isNull);
      for (final type in ['养成', '克制']) {
        await tap(t, add);
        await tap(t, find.text('$type习惯'));
        expect(
          t.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, type)).selected,
          isTrue,
        );
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
      }
      expect(state.habits, isEmpty);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('小习惯 320px 标志、旧导航迁移、模板、返回和底部安全区 $scale', (t) async {
      smallScreen(t);
      final state = await _start(t);
      expect(find.text('今日计划'), findsOneWidget);
      expect(t.widget<MaterialApp>(find.byType(MaterialApp)).title, '小习惯');
      expect(find.text('小习惯'), findsOneWidget);
      final logo = t.getRect(find.byType(HabitLogo));
      final name = t.getRect(find.text('小习惯'));
      expect(logo.right, lessThan(name.left));
      expect(
        name.right,
        lessThanOrEqualTo(t.getTopLeft(find.byTooltip('选择日期')).dx),
      );
      _expectDockInsets(t);
      final bounds = t.getRect(add);
      expect(bounds.width, greaterThanOrEqualTo(48));
      await t.scrollUntilVisible(find.text('阅读 10 分钟'), 140);
      await t.pumpAndSettle();
      await t.tap(find.text('阅读 10 分钟'));
      await t.pumpAndSettle();
      expect(state.habits, isEmpty);
      // A save from the toolbar can pop the editor before the IME closes.
      t.view.viewInsets = const FakeViewPadding(bottom: 180);
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('保存'));
      await t.pump();
      t.view.resetViewInsets();
      await t.pumpAndSettle();
      expect(t.getBottomLeft(find.text('习惯已保存')).dy, lessThan(bounds.top));
      expect(state.habits.single.name, '阅读 10 分钟');
      expect(find.byTooltip('记录 阅读 10 分钟'), findsOneWidget);
      for (final name in ['专注', '统计', '我的']) {
        await t.tap(find.byTooltip(name));
        await t.pumpAndSettle();
        expect(find.text(name), findsOneWidget);
      }
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(state.preferences.selectedTab, AppTab.home);
      expect(find.byTooltip('记录 阅读 10 分钟'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });
  }
}
