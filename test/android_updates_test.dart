import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingzhi/android/common.dart';
import 'package:xingzhi/android/profile.dart';
import 'package:xingzhi/android/updates.dart';
import 'package:xingzhi/app/app_state.dart';

import 'silent_notifications.dart';

const api = 'https://xiaoxiguan.winjayzwj.workers.dev/api/android';
const id = 'f7a1e298-4932-49b3-b480-e24a6b79acda';
const url = '$api/download/$id';
const size = 31000000;
final hash = 'abcd' * 16;
final release = {
  'version': '1.0.2',
  'versionCode': 42,
  'notes': '新增手动检查更新\n优化打卡',
  'size': size,
  'sha256': hash,
  'downloadUrl': url,
};

class _Server extends Fake implements HttpClient, HttpHeaders {
  final calls = <String>[];
  int closed = 0;
  Object? body = {'release': release};
  int status = 200, length = size;
  String etag = '"$hash"';
  bool hang = false;

  @override
  String? value(String name) => name == HttpHeaders.etagHeader ? etag : null;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    calls.add('$method $url');
    if (hang) return Completer<HttpClientRequest>().future;
    return _Request(this);
  }

  @override
  void close({bool force = false}) {
    expect(force, isTrue);
    closed++;
  }
}

class _Request extends Fake implements HttpClientRequest {
  _Request(this.server);
  final _Server server;

  @override
  bool followRedirects = true;

  @override
  Future<HttpClientResponse> close() async {
    expect(followRedirects, isFalse);
    return _Reply(server);
  }
}

class _Reply extends Fake implements HttpClientResponse {
  _Reply(this.server);
  final _Server server;
  @override
  int get statusCode => server.status;
  @override
  int get contentLength => server.length;
  @override
  HttpHeaders get headers => server;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    final bytes = utf8.encode(jsonEncode(server.body));
    return Stream.fromIterable([bytes.take(5).toList(), bytes.skip(5).toList()])
        .listen(
          onData,
          onError: onError,
          onDone: onDone,
          cancelOnError: cancelOnError,
        );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('xingzhi/system');
  final bus = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late _Server server;
  late AndroidUpdates updates;
  late List<MethodCall> opened;

  setUp(() {
    server = _Server();
    updates = AndroidUpdates(createClient: () => server);
    opened = [];
    bus.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getAppVersion') return {'name': '1.0.1', 'code': 41};
      expect(call.method, 'openUpdateDownload');
      opened.add(call);
      return true;
    });
  });
  tearDown(() => bus.setMockMethodCallHandler(channel, null));

  test('属性：仅按系统构建号判断升级，撤回或降级均不提示', () async {
    expect(await updates.installed(), (name: '1.0.1', code: 41));
    expect(server.calls, isEmpty);
    for (final code in [1, 2, 42, 2099999999, 2100000000]) {
      server.body = {
        'release': {...release, 'versionCode': code},
      };
      for (final installed in [code - 1, code, code + 1]) {
        final result = await updates.latest(installed);
        expect(result?.code, installed < code ? code : null);
      }
    }
    server.body = {'release': null};
    expect(await updates.latest(1), isNull);
    expect(server.calls, everyElement('GET $api/latest'));
    expect(server.closed, server.calls.length);
    expect(opened, isEmpty);
  });

  test('属性：错误响应、超限、非同源或畸形链接均不能打开下载', () async {
    for (final value in [
      {},
      {'status': 200},
      {'release': 'unexpected'},
      for (final invalid in [
        {'size': 0},
        {'size': 64 * 1024 * 1024 + 1},
        {'versionCode': 0},
        {'versionCode': 2100000001},
        {'versionCode': '42'},
        {'version': '1.0.0\n其他'},
        {'notes': '长' * 12000},
        {'sha256': 'bad'},
        for (final bad in [
          'http${url.substring(5)}',
          '$url#fragment',
          '$url?redirect=other',
          '$url/..',
          '$url/',
          '$url\n',
          '$api/download/%2e%2e/$id',
          url.replaceFirst('.dev/', '.dev@other.example/'),
          url.replaceFirst('.dev/', '.dev.evil.example/'),
          'intent://$id',
          'file://$id',
          '/api/android/download/$id',
        ])
          {'downloadUrl': bad},
      ])
        {
          'release': {...release, ...invalid},
        },
    ]) {
      server.body = value;
      await expectLater(
        updates.latest(1),
        throwsFormatException,
        reason: value.keys.toString(),
      );
    }
    server.body = {'release': release};
    final update = (await updates.latest(1))!;
    for (final status in [302, 404, 500]) {
      server.status = status;
      await expectLater(updates.latest(1), throwsA(isA<HttpException>()));
      await expectLater(
        updates.openDownload(update),
        throwsA(isA<HttpException>()),
      );
    }
    server.status = 200;
    server.length--;
    await expectLater(updates.openDownload(update), throwsFormatException);
    server.length++;
    server.etag = '"different"';
    await expectLater(updates.openDownload(update), throwsFormatException);
    expect(server.closed, server.calls.length);
    expect(opened, isEmpty);
  });

  Future<void> mount(WidgetTester t) async {
    final state = AppState(notifications: SilentNotifications());
    addTearDown(state.dispose);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 568);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: bambooTheme(Brightness.light),
        home: Scaffold(
          body: ProfilePage(state: state, updates: updates),
        ),
      ),
    );
    await t.scrollUntilVisible(
      find.text('检查更新'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    expect(find.text('当前版本 1.0.1 (41)'), findsOneWidget);
    expect(server.calls, isEmpty);
  }

  testWidgets('打开个人页不联网，点按检查后可取消，确认时只传 ID 给系统', (t) async {
    await mount(t);
    for (final action in ['取消', '前往下载']) {
      await t.tap(find.text('检查更新'));
      await t.pumpAndSettle();
      expect(find.text('发现新版本 1.0.2'), findsOneWidget);
      expect(find.textContaining('优化打卡'), findsOneWidget);
      expect(opened, isEmpty);
      await t.tap(find.text(action));
      await t.pumpAndSettle();
    }
    expect(server.calls, ['GET $api/latest', 'GET $api/latest', 'HEAD $url']);
    expect(opened.single.arguments, id);
  });

  testWidgets('检查期间重复点按不会并发请求，超时释放后可以重试', (t) async {
    await mount(t);
    server.hang = true;
    await t.tap(find.text('检查更新'));
    await t.pump();
    await t.tap(find.text('正在检查更新…'));
    expect(server.calls, hasLength(1));
    await t.pump(const Duration(seconds: 11));
    await t.pumpAndSettle();
    expect(find.text('检查更新失败，请稍后重试'), findsOneWidget);
    expect(server.closed, 1);
    server.hang = false;
    server.body = {'release': null};
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
    await t.tap(find.text('检查更新'));
    await t.pumpAndSettle();
    expect(find.text('暂无可用更新'), findsOneWidget);
    expect(server.closed, 2);
    expect(opened, isEmpty);
  });
}
