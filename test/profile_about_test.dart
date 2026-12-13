import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingzhi/android/common.dart';
import 'package:xingzhi/android/profile.dart';
import 'package:xingzhi/android/updates.dart';
import 'package:xingzhi/app/app_state.dart';

import 'silent_notifications.dart';

class _OfflineUpdates extends AndroidUpdates {
  int requests = 0;

  @override
  Future<InstalledVersion> installed() async => (name: '2.3.4', code: 56);

  @override
  Future<AndroidRelease?> latest(int installedCode) async {
    requests++;
    throw const SocketException('offline');
  }
}

void main() {
  for (final (scale, assisted, height) in [
    (1.0, false, 40.0),
    (1.0, true, 44.0),
    (1.5, false, kMinInteractiveDimension),
  ]) {
    testWidgets('个人页 $scale 倍字体、辅助导航 $assisted，备份行紧凑，关于页展示本机版本且离线可用', (
      tester,
    ) async {
      final state = AppState(notifications: SilentNotifications());
      addTearDown(state.dispose);
      final updates = _OfflineUpdates();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        MaterialApp(
          theme: bambooTheme(Brightness.light),
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(accessibleNavigation: assisted),
              child: Scaffold(
                body: ProfilePage(state: state, updates: updates),
              ),
            ),
          ),
        ),
      );
      await tester.scrollUntilVisible(
        find.text('关于小习惯'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      for (final name in ['导出 JSON 备份', '导出 CSV 表格', '恢复备份']) {
        final tile = find.widgetWithText(ListTile, name);
        expect(tester.getSize(tile).height, height);
      }
      final check = find.widgetWithText(ListTile, '检查更新');
      final about = find.widgetWithText(ListTile, '关于小习惯');
      expect(tester.widget<ListTile>(check).subtitle, isNull);
      expect(tester.getSize(check).height, tester.getSize(about).height);
      expect(tester.widget<Text>(find.text('检查更新')).style?.fontSize, 14);
      expect(find.textContaining('当前版本'), findsNothing);
      await tester.tap(find.text('关于小习惯'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(HabitLogo),
        ),
        findsOneWidget,
      );
      expect(find.text('小习惯'), findsOneWidget);
      expect(find.text('版本 2.3.4 (56)'), findsOneWidget);
      expect(find.text('开发者'), findsOneWidget);
      expect(find.text('曾文杰'), findsOneWidget);
      expect(find.textContaining('数据保存在本机'), findsOneWidget);
      expect(updates.requests, 1);
      expect(find.byType(SnackBar), findsNothing);
      await tester.tap(find.text('知道了'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      await tester.tap(find.text('检查更新'));
      await tester.pumpAndSettle();
      expect(updates.requests, 2);
      expect(find.text('无法连接更新服务，请检查网络后重试'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
