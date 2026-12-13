import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingzhi/android/panda_app.dart';
import 'package:xingzhi/app/app_state.dart';
import 'package:xingzhi/domain/backup_rules.dart';
import 'package:xingzhi/domain/icon_catalog.dart';
import 'package:xingzhi/domain/models.dart';

import 'silent_notifications.dart';

class _EditorState extends AppState {
  _EditorState() : super(notifications: SilentNotifications());

  @override
  Future<void> initialize() async => isLoading = false;

  @override
  Future<int> createHabit({
    required Habit habit,
    List<Reminder> newReminders = const [],
  }) async {
    habits = [habit.copyWith(id: 1)];
    notifyListeners();
    return 1;
  }

  @override
  Future<void> updateHabit({
    required Habit habit,
    List<Reminder> newReminders = const [],
  }) async {
    habits = [habit];
    notifyListeners();
  }

  @override
  Future<void> updatePlanner(PlannerRow request, {DateTime? localNow}) async {
    applyPlanner(planner, request, DateTime.now().millisecondsSinceEpoch);
    notifyListeners();
  }
}

Future<void> _tap(WidgetTester t, Finder target) async {
  if (target.hitTestable().evaluate().isEmpty) {
    await t.ensureVisible(target);
    await t.pumpAndSettle();
  }
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<_EditorState> _create(WidgetTester t, String action) async {
  final state = _EditorState();
  addTearDown(state.dispose);
  await t.pumpWidget(PandaApp(state: state));
  await t.pumpAndSettle();
  await _tap(t, find.byTooltip('新建'));
  await _tap(t, find.text(action).last);
  return state;
}

Finder _tile(String id) => find.byKey(ValueKey('icon-$id'));

Future<void> _search(WidgetTester t, String query) async {
  await t.enterText(find.byKey(const ValueKey('icon-search')), query);
  await t.pumpAndSettle();
}

void _expectArt(String id) {
  expect(
    find.image(AssetImage('assets/android/actions/$id.png')),
    findsOneWidget,
  );
}

void main() {
  final choose = find.byTooltip('选择图标');
  final save = find.byTooltip('保存');
  test('98 个图标各归属一个分类，清单与打包后的 PNG 一一匹配', () async {
    expect(habitIcons, hasLength(98));
    expect(habitIcons.values, everyElement(isNotEmpty));
    expect(iconGroups.values, everyElement(isNotEmpty));
    final ids = iconGroups.values.expand((group) => group).toList();
    expect(ids.toSet(), hasLength(ids.length));
    expect(ids, orderedEquals(habitIcons.keys));
    const dir = 'assets/android/actions/';
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final files = manifest.listAssets().where((path) => path.startsWith(dir));
    expect(files, unorderedEquals(ids.map((id) => '$dir$id.png')));
  });

  testWidgets('习惯的指定图标优先于名称，编辑取消保留原图，恢复自动后重新匹配', (t) async {
    final state = await _create(t, '养成习惯');
    await _tap(t, choose);
    await _tap(t, find.widgetWithText(ChoiceChip, '运动'));
    expect(_tile('reading'), findsNothing);
    await _tap(t, _tile('basketball'));
    await t.enterText(find.byType(TextField).first, '阅读半小时');
    await t.pumpAndSettle();
    _expectArt('basketball');
    await _tap(t, save);
    expect(state.habits.single.iconId, 'basketball');
    _expectArt('basketball');

    await _tap(t, find.text('阅读半小时'));
    await _tap(t, find.byTooltip('编辑习惯'));
    await _tap(t, choose);
    await _search(t, '篮球');
    expect(t.getSemantics(_tile('basketball')), isSemantics(isSelected: true));
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    _expectArt('basketball');

    await _tap(t, choose);
    await _search(t, '吉他');
    await _tap(t, _tile('guitar'));
    _expectArt('guitar');
    expect(state.habits.single.iconId, 'basketball');
    await _tap(t, save);
    expect(state.habits.single.iconId, 'guitar');
    _expectArt('guitar');
    await _tap(t, find.byTooltip('编辑习惯'));
    await _tap(t, choose);
    await _tap(t, find.text('自动匹配'));
    await _tap(t, save);
    expect(state.habits.single.iconId, isNull);
    _expectArt('reading');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('倒数日保存后列表显示指定图标，编辑切回自动只更新原记录', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    final state = await _create(t, '倒数日');
    await t.enterText(find.byType(TextFormField), '旅行出发');
    await _tap(t, choose);
    await _search(t, '生日');
    await _tap(t, _tile('birthday'));
    await _tap(t, find.text('保存'));
    final item = state.planner['dates'].single;
    expect(item['iconId'], 'birthday');
    _expectArt('birthday');
    await _tap(t, find.text('旅行出发'));
    await _tap(t, choose);
    await _tap(t, find.text('自动匹配'));
    await _tap(t, find.text('保存'));
    final updated = state.planner['dates'].single;
    expect(updated['id'], item['id']);
    expect(updated['iconId'], isNull);
    _expectArt('travel');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('新建页标识色与星期在常用宽度下不会单独换行', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(411, 980);
    addTearDown(t.view.reset);
    await _create(t, '养成习惯');
    for (final width in [411.0, 390.0, 360.0, 320.0]) {
      t.view.physicalSize = Size(width, 980);
      await t.pumpAndSettle();
      for (final (finder, count) in [
        (find.byType(CircleAvatar), 8),
        (find.byType(FilterChip), 7),
      ]) {
        expect(finder, findsNWidgets(count));
        final rows = <int, int>{};
        for (var i = 0; i < count; i++) {
          final y = t.getCenter(finder.at(i)).dy.round();
          rows[y] = (rows[y] ?? 0) + 1;
        }
        expect(rows.values, everyElement(greaterThanOrEqualTo(3)));
        if (width == 411) expect(rows, hasLength(1));
      }
    }
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('320×568 大字号克制习惯可清空无结果搜索，键盘上方能选择图标', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 568);
    t.view.padding = const FakeViewPadding(top: 24, bottom: 24);
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final state = await _create(t, '克制习惯');
    await t.enterText(find.byType(TextField).first, '少喝奶茶');
    await _tap(t, choose);
    t.view.viewInsets = const FakeViewPadding(bottom: 180);
    await _search(t, '没有这个名字');
    expect(find.text('没有匹配的图标'), findsOneWidget);
    await _tap(t, find.byTooltip('清空搜索'));
    expect(find.text('没有匹配的图标'), findsNothing);
    await _search(t, '熊猫');
    final panda = _tile('panda');
    expect(panda.hitTestable(), findsOneWidget);
    expect(t.getBottomRight(panda).dy, lessThanOrEqualTo(568 - 180));
    await _tap(t, panda);
    t.view.resetViewInsets();
    await t.pumpAndSettle();
    await _tap(t, save);
    expect(state.habits.single.type, HabitType.quota);
    expect(state.habits.single.iconId, 'panda');
    await t.pumpWidget(const SizedBox());
  });
}
