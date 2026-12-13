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

const api = 'https://xingzhi-releases-winjayzwj.pages.dev/api/apps/xiaoxiguan';
const legacyApi = 'https://xiaoxiguan.winjayzwj.workers.dev/api/android';
const github =
    'https://api.github.com/repos/winjayzwj/Xingzhi/releases?per_page=10';
const githubDownload = 'https://github.com/winjayzwj/Xingzhi/releases/download';
const allSources = ['GET $api/latest', 'GET $legacyApi/latest', 'GET $github'];
const id = 'f7a1e298-4932-49b3-b480-e24a6b79acda';
const url = '$api/download/$id';
const legacyUrl = '$legacyApi/download/$id';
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

Map<String, Object> githubRelease({
  String version = '1.0.2',
  int code = 42,
  Map<String, Object?> asset = const {},
}) {
  final tag = 'android-v$version-$code';
  final name = 'SmallHabits-$version-$code-arm64.apk';
  return {
    'draft': false,
    'prerelease': false,
    'tag_name': tag,
    'body': '更新说明',
    'assets': [
      {
        'id': 123,
        'state': 'uploaded',
        'name': name,
        'size': size,
        'digest': 'sha256:$hash',
        'browser_download_url': '$githubDownload/$tag/$name',
        ...asset,
      },
    ],
  };
}

class _Server extends Fake implements HttpClient, HttpHeaders {
  final calls = <String>[];
  int closed = 0;
  Object? body = {'release': release};
  int status = 200, length = size;
  String etag = '"$hash"';
  bool hang = false;
  void Function(String call)? onOpen;
  @override
  String? userAgent;

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    expect(name.toLowerCase(), isNot(anyOf('authorization', 'cookie')));
  }

  @override
  String? value(String name) => name == HttpHeaders.etagHeader ? etag : null;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    calls.add('$method $url');
    onOpen?.call(calls.last);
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
  HttpHeaders get headers => server;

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
      expect(call.method, anyOf('openUpdateDownload', 'openGitHubDownload'));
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
          legacyUrl,
          'http${url.substring(5)}',
          '$url#fragment',
          '$url?redirect=other',
          '$url/..',
          '$url/',
          '$url\n',
          '$api/download/%2e%2e/$id',
          url.replaceFirst('xiaoxiguan/', 'another-app/'),
          url.replaceFirst('.dev/', '.dev:444/'),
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
      final before = server.calls.length;
      await expectLater(
        updates.latest(1),
        throwsFormatException,
        reason: value.keys.toString(),
      );
      expect(server.calls.skip(before), ['GET $api/latest']);
    }
    server.body = {'release': release};
    final update = (await updates.latest(1))!;
    for (final status in [302, 401, 404, 429, 500, 503]) {
      server.status = status;
      final before = server.calls.length;
      await expectLater(updates.latest(1), throwsA(isA<HttpException>()));
      await expectLater(
        updates.openDownload(update),
        throwsA(isA<HttpException>()),
      );
      expect(server.calls.skip(before), [
        'GET $api/latest',
        if (status >= 500) 'GET $legacyApi/latest',
        if (status >= 500) 'GET $github',
        'HEAD $url',
        if (status >= 500) 'HEAD $legacyUrl',
      ]);
    }
    server.status = 200;
    server.length--;
    await expectLater(updates.openDownload(update), throwsFormatException);
    server.length++;
    server.etag = '"different"';
    await expectLater(updates.openDownload(update), throwsFormatException);
    expect(server.calls.reversed.take(2), ['HEAD $url', 'HEAD $url']);
    expect(server.closed, server.calls.length);
    expect(opened, isEmpty);
  });

  test('超时、断网、TLS 或服务端异常仅重试一次，下载优先使用成功的更新源', () async {
    for (final cause in [
      TimeoutException('timeout'),
      const SocketException('offline'),
      const HandshakeException('TLS'),
      500,
      503,
    ]) {
      final closed = server.closed;
      server.calls.clear();
      opened.clear();
      server.body = {
        'release': {...release, 'downloadUrl': legacyUrl},
      };
      server.onOpen = (call) {
        server.status = 200;
        if (call != 'GET $api/latest') return;
        if (cause is! int) throw cause;
        server.status = cause;
      };
      final update = (await updates.latest(41))!;
      expect(opened, isEmpty);
      await updates.openDownload(update);
      expect(server.calls, [
        'GET $api/latest',
        'GET $legacyApi/latest',
        'HEAD $legacyUrl',
      ]);
      expect(opened.single.arguments, {'id': id, 'legacy': true});
      expect(opened.single.method, 'openUpdateDownload');
      expect(server.closed - closed, server.calls.length);
    }
  });

  test('备用源响应中的链接也必须匹配此次请求，拒绝跨源和伪造链接', () async {
    server.onOpen = (call) {
      if (call == 'GET $api/latest') throw const SocketException('offline');
    };
    for (final bad in [
      url,
      legacyUrl.replaceFirst('.dev/', '.dev@other.example/'),
      legacyUrl.replaceFirst('android/', 'apps/xiaoxiguan/'),
      '$legacyUrl?redirect=other',
      '$legacyUrl#extra',
    ]) {
      server.calls.clear();
      server.body = {
        'release': {...release, 'downloadUrl': bad},
      };
      await expectLater(updates.latest(41), throwsFormatException);
      expect(server.calls, ['GET $api/latest', 'GET $legacyApi/latest']);
    }
    expect(opened, isEmpty);
  });

  test('HEAD 双向切换以最终校验通过的源为准，校验失败不打开浏览器', () async {
    for (final legacy in [false, true]) {
      final first = legacy ? legacyUrl : url;
      final second = legacy ? url : legacyUrl;
      server.body = {
        'release': {...release, 'downloadUrl': first},
      };
      server.onOpen = (call) {
        if (call == 'HEAD $first' || legacy && call == 'GET $api/latest') {
          throw const SocketException('offline');
        }
      };
      final update = (await updates.latest(41))!;
      server.calls.clear();
      opened.clear();
      server.etag = '"different"';
      await expectLater(updates.openDownload(update), throwsFormatException);
      expect(server.calls, ['HEAD $first', 'HEAD $second']);
      expect(opened, isEmpty);
      server.calls.clear();
      server.etag = '"$hash"';
      await updates.openDownload(update);
      expect(server.calls, ['HEAD $first', 'HEAD $second']);
      expect(opened.single.arguments, {'id': id, 'legacy': !legacy});
      expect(opened.single.method, 'openUpdateDownload');
    }
  });

  void offlineWorkers(List<Object> releases) {
    server.body = releases;
    server.onOpen = (call) {
      if (call != 'GET $github') throw const SocketException('offline');
    };
  }

  test('备用服务明确撤回、拒绝或返回格式错误时，不再查询 GitHub', () async {
    server.onOpen = (call) {
      if (call == 'GET $api/latest') throw TimeoutException('timeout');
    };
    server.body = {'release': null};
    expect(await updates.latest(41), isNull);
    server.body = {'release': release};
    await expectLater(updates.latest(41), throwsFormatException);
    server.status = 404;
    await expectLater(updates.latest(41), throwsA(isA<HttpException>()));
    expect(server.calls, [
      for (int i = 0; i < 3; i++) ...[
        'GET $api/latest',
        'GET $legacyApi/latest',
      ],
    ]);
    expect(server.closed, server.calls.length);
    expect(opened, isEmpty);
  });

  test('两个服务都不可用时按构建号选择最高正式 GitHub APK，确认前只复核 GitHub', () async {
    server.onOpen = (call) {
      if (call == 'GET $api/latest') throw const HandshakeException('TLS');
      server.status = call == 'GET $legacyApi/latest' ? 503 : 200;
    };
    server.body = [
      {...githubRelease(code: 80), 'draft': true},
      githubRelease(version: '3.0.0', code: 9),
      githubRelease(),
      {...githubRelease(code: 51), 'prerelease': true},
      {...githubRelease(code: 50), 'assets': []},
      githubRelease(code: 41),
    ];
    final update = (await updates.latest(41))!;
    expect(server.calls, allSources);
    expect(update.code, 42);
    expect(update.version, '1.0.2');
    expect(update.notes, contains('更新说明'));
    expect(update.sha256, hash);
    expect(update.size, size);
    expect(opened, isEmpty);
    await updates.openDownload(update);
    expect(server.calls, [...allSources, 'GET $github']);
    expect(opened.single.method, 'openGitHubDownload');
    expect(opened.single.arguments, {'version': '1.0.2', 'code': 42});
    expect(await updates.latest(42), isNull);
    expect(await updates.latest(43), isNull);
    expect(server.closed, server.calls.length);
  });

  test('GitHub 只有草稿、无附件或来源及摘要不符时，不得报告已是最新', () async {
    const expected =
        '$githubDownload/android-v1.0.2-42/SmallHabits-1.0.2-42-arm64.apk';
    offlineWorkers([]);
    for (final invalid in [
      <Object>[],
      [
        {...githubRelease(), 'draft': true},
      ],
      [
        {...githubRelease(), 'prerelease': true},
      ],
      [
        {...githubRelease(), 'assets': []},
      ],
      [
        {...githubRelease(), 'tag_name': 'ios-v1.0.2-42'},
      ],
      [
        {...githubRelease(), 'tag_name': 'android-v1.0.2-43'},
      ],
      for (final asset in [
        {'id': 0},
        {'state': 'open'},
        {'name': 'not-a-release.apk'},
        {'size': 0},
        {'size': 64 * 1024 * 1024 + 1},
        {'digest': null},
        {'digest': 'sha256:bad'},
        {'digest': 'sha1:$hash'},
        for (final bad in [
          expected.replaceFirst('https:', 'http:'),
          expected.replaceFirst('.com/', '.com.evil.example/'),
          expected.replaceFirst('.com/', '.com@other.example/'),
          expected.replaceFirst('/winjayzwj/', '/unknown/'),
          expected.replaceFirst('/Xingzhi/', '/other/'),
          expected.replaceFirst('-42/', '-41/'),
          expected.replaceFirst('arm64', 'arm32'),
          '$expected?redirect=other',
          '$expected#other',
        ])
          {'browser_download_url': bad},
      ])
        [githubRelease(asset: asset)],
    ]) {
      server.calls.clear();
      server.body = invalid;
      await expectLater(
        updates.latest(41),
        throwsA(isA<GitHubReleaseMissing>()),
        reason: '$invalid',
      );
      expect(server.calls, allSources);
    }
    expect(opened, isEmpty);
  });

  test('GitHub 版本撤回、替换附件或复核失败时禁止打开旧下载地址', () async {
    offlineWorkers([githubRelease()]);
    final update = (await updates.latest(41))!;
    for (final changed in [
      <Object>[],
      [
        {...githubRelease(), 'draft': true},
      ],
      [
        {...githubRelease(), 'prerelease': true},
      ],
      [githubRelease(code: 43)],
      [githubRelease(version: '1.0.3')],
      [
        githubRelease(asset: {'id': 124}),
      ],
      [
        githubRelease(asset: {'size': size - 1}),
      ],
      [
        githubRelease(asset: {'digest': 'sha256:${'0' * 64}'}),
      ],
    ]) {
      server.calls.clear();
      server.body = changed;
      await expectLater(
        updates.openDownload(update),
        throwsA(isA<Exception>()),
      );
      expect(server.calls, ['GET $github']);
      expect(opened, isEmpty);
    }
    server.calls.clear();
    server.status = 429;
    await expectLater(
      updates.openDownload(update),
      throwsA(isA<HttpException>()),
    );
    expect(server.calls, ['GET $github']);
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
    expect(find.textContaining('当前版本'), findsNothing);
    expect(
      t.widget<ListTile>(find.widgetWithText(ListTile, '检查更新')).subtitle,
      isNull,
    );
    expect(server.calls, isEmpty);
  }

  testWidgets('GitHub 暂无合格版本时说明原因，与已是最新区分', (t) async {
    await mount(t);
    offlineWorkers([]);
    await t.tap(find.text('检查更新'));
    await t.pumpAndSettle();
    expect(find.text('更新服务暂不可用，GitHub 暂无可用版本'), findsOneWidget);
    expect(find.text('暂无可用更新'), findsNothing);
    expect(server.calls, allSources);
    expect(opened, isEmpty);
  });

  testWidgets('打开个人页不联网，点按检查后可取消，确认时只传 ID 和来源标记给系统', (t) async {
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
    expect(opened.single.method, 'openUpdateDownload');
    expect(opened.single.arguments, {'id': id, 'legacy': false});
  });

  testWidgets('检查期间重复点按不会并发请求，超时释放后可以重试', (t) async {
    await mount(t);
    server.hang = true;
    await t.tap(find.text('检查更新'));
    await t.pump();
    await t.tap(find.text('正在检查更新…'));
    expect(server.calls, hasLength(1));
    await t.pump(const Duration(seconds: 4));
    expect(server.calls, ['GET $api/latest', 'GET $legacyApi/latest']);
    expect(server.closed, 1);
    expect(find.text('正在检查更新…'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    expect(server.calls, allSources);
    expect(server.closed, 2);
    expect(find.text('正在检查更新…'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(find.text('无法连接更新服务，请检查网络后重试'), findsOneWidget);
    expect(server.closed, 3);
    server.hang = false;
    server.body = {'release': null};
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
    await t.tap(find.text('检查更新'));
    await t.pumpAndSettle();
    expect(find.text('暂无可用更新'), findsOneWidget);
    expect(server.closed, 4);
    expect(opened, isEmpty);
  });
}
