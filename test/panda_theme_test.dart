import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingzhi/android/common.dart';
import 'package:xingzhi/android/panda_app.dart';
import 'package:xingzhi/app/app_state.dart';
import 'package:xingzhi/domain/models.dart';

import 'silent_notifications.dart';

class _ThemeState extends AppState {
  _ThemeState() : super(notifications: SilentNotifications());

  @override
  Future<void> initialize() async => isLoading = false;

  @override
  Future<void> selectTab(AppTab tab) async {
    preferences = preferences.copyWith(selectedTab: tab);
    notifyListeners();
  }

  @override
  Future<void> setPalette(PandaPalette value) async {
    preferences = preferences.copyWith(palette: value);
    notifyListeners();
  }

  @override
  Future<void> setTheme(XingzhiThemePreference themeMode) async {
    preferences = preferences.copyWith(themeMode: themeMode);
    notifyListeners();
  }
}

Future<_ThemeState> _mount(WidgetTester t) async {
  final state = _ThemeState();
  addTearDown(state.dispose);
  await t.pumpWidget(PandaApp(state: state));
  await t.pumpAndSettle();
  return state;
}

Finder _option(PandaPalette value) =>
    find.byKey(ValueKey('palette-${value.name}'));

Future<void> _tap(WidgetTester t, Finder finder) async {
  if (finder.hitTestable().evaluate().isEmpty) {
    await t.ensureVisible(finder);
    await t.pumpAndSettle();
  }
  await t.tap(finder);
  await t.pumpAndSettle();
}

ThemeData _theme(WidgetTester t) => Theme.of(t.element(find.byType(Scaffold)));

void main() {
  testWidgets('首页默认纯白，主题色同步改变背景和强调色，晨曦插画仅按选择显示', (t) async {
    final state = await _mount(t);
    final sunrise = find.image(const AssetImage('assets/android/sunrise.webp'));
    final initial = _theme(t);
    expect(state.preferences.palette, PandaPalette.white);
    expect(initial.scaffoldBackgroundColor, Colors.white);
    expect(sunrise, findsNothing);

    await _tap(t, find.byTooltip('我的'));
    await _tap(t, _option(PandaPalette.sky));
    expect(state.preferences.palette, PandaPalette.sky);
    final sky = _theme(t);
    expect(sky.scaffoldBackgroundColor, isNot(Colors.white));
    expect(sky.colorScheme.primary, isNot(initial.colorScheme.primary));
    await _tap(t, find.byTooltip('今日'));
    expect(_theme(t).scaffoldBackgroundColor, sky.scaffoldBackgroundColor);
    expect(_theme(t).colorScheme.primary, sky.colorScheme.primary);
    expect(sunrise, findsNothing);

    await _tap(t, find.byTooltip('我的'));
    await _tap(t, _option(PandaPalette.sunrise));
    await _tap(t, find.byTooltip('今日'));
    expect(sunrise, findsOneWidget);
    await _tap(t, find.byTooltip('我的'));
    await _tap(t, _option(PandaPalette.white));
    await _tap(t, find.byTooltip('今日'));
    expect(_theme(t).scaffoldBackgroundColor, Colors.white);
    expect(_theme(t).colorScheme.primary, initial.colorScheme.primary);
    expect(sunrise, findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('320×568 大字号可选择所有主题色，深浅模式与主题色互相独立', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 568);
    t.view.padding = const FakeViewPadding(top: 24, bottom: 24);
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final state = await _mount(t);
    await _tap(t, find.byTooltip('我的'));
    await _tap(t, find.text('深色'));
    for (final palette in PandaPalette.values) {
      await _tap(t, _option(palette));
      expect(state.preferences.palette, palette);
      expect(state.preferences.themeMode, XingzhiThemePreference.dark);
      expect(_theme(t).brightness, Brightness.dark);
    }
    final last = state.preferences.palette;
    await _tap(t, find.text('浅色'));
    expect(state.preferences.palette, last);
    expect(_theme(t).brightness, Brightness.light);
    await _tap(t, find.text('跟随系统'));
    expect(state.preferences.themeMode, XingzhiThemePreference.system);
    expect(state.preferences.palette, last);
    await t.pumpWidget(const SizedBox());
  });

  test('各主题色的正文、辅助文字、按钮和选中标签在深浅模式下对比度不低于 4.5', () {
    for (final palette in PandaPalette.values) {
      for (final brightness in Brightness.values) {
        final theme = bambooTheme(brightness, palette);
        final colors = theme.colorScheme;
        for (final (label, ink, fill) in [
          ('正文', colors.onSurface, theme.scaffoldBackgroundColor),
          ('辅助文字', colors.onSurfaceVariant, theme.scaffoldBackgroundColor),
          ('按钮', colors.onPrimary, colors.primary),
          ('选中标签', colors.onSecondaryContainer, colors.secondaryContainer),
        ]) {
          final a = ink.computeLuminance() + .05;
          final b = fill.computeLuminance() + .05;
          expect(
            a > b ? a / b : b / a,
            greaterThanOrEqualTo(4.5),
            reason: '$palette $brightness $label',
          );
        }
      }
    }
  });
}
