import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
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
const firstSources = ['GET $github', 'GET $api/latest'];
const allSources = [...firstSources, 'GET $legacyApi/latest'];
const id = 'f7a1e298-4932-49b3-b480-e24a6b79acda';
const url = '$api/download/$id';
const legacyUrl = '$legacyApi/download/$id';
const githubAsset =
    'https://api.github.com/repos/winjayzwj/Xingzhi/releases/assets/123';
const direct =
    '$githubDownload/android-v1.0.2-42/SmallHabits-1.0.2-42-arm64.apk';
const cdn = 'https://release-assets.githubusercontent.com/secret?sig=test';
const apk = [80, 75, 3, 4, 9, 7, 5, 3, 1, 0];
const size = 10;
final hash = sha256.convert(apk).toString();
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
  Object? githubBody = [];
  int githubStatus = 200;
  String? location;
  List<int> content = apk;
  bool get isFile => !isGitHub && !calls.last.endsWith('/latest');
  final accepts = <String>[];
  String installer = 'installer';
  bool allowed = false;
  bool get isGitHub => calls.last == 'GET $github';
  int status = 200, length = size;
  String etag = '"$hash"';
  bool hang = false;
  void Function(String call)? onOpen;
  @override
  String? userAgent;

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    expect(name.toLowerCase(), isNot(anyOf('authorization', 'cookie')));
    if (name.toLowerCase() == 'accept' && isFile) accepts.add(value.toString());
  }

  @override
  String? value(String name) => switch (name) {
    HttpHeaders.etagHeader => etag,
    HttpHeaders.locationHeader => location,
    _ => null,
  };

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
  int get statusCode => server.isGitHub ? server.githubStatus : server.status;
  @override
  int get contentLength => server.length;
  @override
  HttpHeaders get headers => server;

  @override
  Stream<List<int>> timeout(
    Duration timeLimit, {
    void Function(EventSink<List<int>>)? onTimeout,
  }) => _stream.timeout(timeLimit, onTimeout: onTimeout);

  Stream<List<int>> get _stream {
    final bytes = server.isFile
        ? server.content
        : utf8.encode(
            jsonEncode(server.isGitHub ? server.githubBody : server.body),
          );
    return Stream.fromIterable([
      bytes.take(5).toList(),
      bytes.skip(5).toList(),
    ]);
  }

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return _stream.listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }
}

// Widget tests run on a virtual clock. Real file transfers run in the
// integration tests below, outside the fake async zone.
class _DownloadSpy extends AndroidUpdates {
  _DownloadSpy(_Server server) : super(createClient: () => server);
  final requested = <AndroidRelease>[];
  Completer<void>? downloading;
  bool waiting = false;
  int resumed = 0;

  @override
  bool get awaitingPermission => waiting;

  @override
  Future<String> resumeInstall() async {
    resumed++;
    waiting = false;
    return 'installer';
  }

  @override
  Future<String> openDownload(
    AndroidRelease release, {
    void Function(double)? onProgress,
  }) async {
    requested.add(release);
    if (downloading case final pending?) {
      onProgress?.call(.42);
      await pending.future;
      waiting = true;
    }
    onProgress?.call(1);
    return waiting ? 'permission' : 'installer';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('xingzhi/system');
  final bus = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late _Server server;
  late AndroidUpdates updates;
  late List<MethodCall> opened;
  late Directory root;
  File downloaded() => File((opened.last.arguments as Map)['path'] as String);
  void verifyInstall() {
    expect(opened.single.method, 'installUpdate');
    final file = downloaded();
    expect(file.path, startsWith('${root.path}/xingzhi-update-'));
    expect(file.path, endsWith('/update.apk'));
    expect(file.readAsBytesSync(), apk);
    expect(opened.single.arguments, {
      'path': file.path,
      'version': '1.0.2',
      'code': 42,
      'sha256': hash,
    });
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('small-habits-apk-test-');
    addTearDown(() => root.deleteSync(recursive: true));
    server = _Server();
    updates = AndroidUpdates(createClient: () => server);
    opened = [];
    bus.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getAppVersion') return {'name': '1.0.1', 'code': 41};
      if (call.method == 'getUpdateDirectory') return root.path;
      if (call.method == 'canInstallUpdates') return server.allowed;
      expect(call.method, 'installUpdate');
      opened.add(call);
      return server.installer;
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
    expect(server.calls, [for (int i = 0; i < 16; i++) ...firstSources]);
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
      expect(server.calls.skip(before), firstSources);
    }
    server.body = {'release': release};
    final update = (await updates.latest(1))!;
    for (final status in [302, 401, 404, 429, 500, 503]) {
      server.status = status;
      server.githubStatus = 429;
      final before = server.calls.length;
      await expectLater(updates.latest(1), throwsA(isA<HttpException>()));
      await expectLater(
        updates.openDownload(update),
        throwsA(isA<HttpException>()),
      );
      expect(server.calls.skip(before), [
        ...firstSources,
        if (status >= 500) 'GET $legacyApi/latest',
        'GET $url',
        if (status >= 500) 'GET $legacyUrl',
      ]);
    }
    server.status = 200;
    server.length--;
    await expectLater(updates.openDownload(update), throwsFormatException);
    server.length++;
    server.etag = '"different"';
    await expectLater(updates.openDownload(update), throwsFormatException);
    expect(server.calls.reversed.take(2), ['GET $url', 'GET $url']);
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
      expect(server.calls, [...allSources, 'GET $legacyUrl']);
      verifyInstall();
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
      expect(server.calls, allSources);
    }
    expect(opened, isEmpty);
  });

  test('GET 下载可双向切换，校验失败不启动安装', () async {
    for (final legacy in [false, true]) {
      final first = legacy ? legacyUrl : url;
      final second = legacy ? url : legacyUrl;
      server.body = {
        'release': {...release, 'downloadUrl': first},
      };
      server.onOpen = (call) {
        if (call == 'GET $first' || legacy && call == 'GET $api/latest') {
          throw const SocketException('offline');
        }
      };
      final update = (await updates.latest(41))!;
      server.calls.clear();
      opened.clear();
      server.etag = '"different"';
      await expectLater(updates.openDownload(update), throwsFormatException);
      expect(server.calls, ['GET $first', 'GET $second']);
      expect(opened, isEmpty);
      server.calls.clear();
      server.etag = '"$hash"';
      await updates.openDownload(update);
      expect(server.calls, ['GET $first', 'GET $second']);
      verifyInstall();
    }
  });

  void offlineWorkers(List<Object> releases) {
    server.githubBody = releases;
    server.onOpen = (call) {
      if (call != 'GET $github') throw const SocketException('offline');
    };
  }

  test('备用服务明确撤回、拒绝或返回格式错误时，不再重试', () async {
    server.onOpen = (call) {
      if (call == 'GET $api/latest') throw TimeoutException('timeout');
    };
    server.body = {'release': null};
    expect(await updates.latest(41), isNull);
    server.body = {'release': release};
    await expectLater(updates.latest(41), throwsFormatException);
    server.status = 404;
    await expectLater(updates.latest(41), throwsA(isA<HttpException>()));
    expect(server.calls, [for (int i = 0; i < 3; i++) ...allSources]);
    expect(server.closed, server.calls.length);
    expect(opened, isEmpty);
  });

  test('GitHub 有更新时优先返回最高正式版，即使后台有更高版本，下载前只复核 GitHub', () async {
    server.body = {
      'release': {...release, 'versionCode': 50},
    };
    server.githubBody = [
      {...githubRelease(code: 80), 'draft': true},
      githubRelease(version: '3.0.0', code: 9),
      githubRelease(),
      {...githubRelease(code: 51), 'prerelease': true},
      {...githubRelease(code: 50), 'assets': []},
      githubRelease(code: 41),
    ];
    final update = (await updates.latest(41))!;
    expect(server.calls, ['GET $github']);
    expect(update.source, UpdateSource.github);
    expect(update.code, 42);
    expect(update.version, '1.0.2');
    expect(update.notes, contains('更新说明'));
    expect(update.sha256, hash);
    expect(update.size, size);
    expect(opened, isEmpty);
    await updates.openDownload(update);
    expect(server.calls, ['GET $github', 'GET $github', 'GET $githubAsset']);
    expect(server.accepts, ['application/octet-stream']);
    verifyInstall();
    expect((await updates.latest(42))?.code, 50);
    expect((await updates.latest(43))?.code, 50);
    expect(await updates.latest(50), isNull);
    expect(server.calls.skip(3), [for (var i = 0; i < 3; i++) ...firstSources]);
    expect(server.closed, server.calls.length);
  });

  test('GitHub 附件接口限流时应用内回退到下载直链，仅跟随可信 CDN，进度在摘要通过后完成', () async {
    server.githubBody = [githubRelease()];
    final update = (await updates.latest(41))!;
    server.onOpen = (call) {
      server.status = switch (call) {
        'GET $githubAsset' => 429,
        'GET $direct' => 302,
        _ => 200,
      };
      server.location = cdn;
    };
    final progress = <double>[];
    expect(
      await updates.openDownload(update, onProgress: progress.add),
      'installer',
    );
    expect(progress, [0, .5, 1]);
    expect(server.calls, [
      'GET $github',
      'GET $github',
      'GET $githubAsset',
      'GET $direct',
      'GET $cdn',
    ]);
    expect(server.closed, server.calls.length);
    verifyInstall();
  });

  test('属性：恶意跳转、端口、降级、循环跳转和无效状态均不创建可安装文件', () async {
    server.githubBody = [githubRelease()];
    final update = (await updates.latest(41))!;
    for (final location in [
      null,
      '',
      'https://evil.example/apk',
      'http://objects.githubusercontent.com/file',
      'https://release-assets.githubusercontent.com.attacker.example/file',
      'https://user@release-assets.githubusercontent.com/file',
      'https://release-assets.githubusercontent.com@attacker.example/file',
      'https://release-assets.githubusercontent.com:443/file',
      'https://release-assets.githubusercontent.com:1234/file',
      'https://objects.githubusercontent.com/file#fragment',
    ]) {
      server.status = 302;
      server.location = location;
      server.calls.clear();
      await expectLater(updates.openDownload(update), throwsFormatException);
      expect(server.calls, ['GET $github', 'GET $githubAsset']);
      expect(root.listSync(), isEmpty);
    }
    server.location = cdn;
    server.calls.clear();
    await expectLater(updates.openDownload(update), throwsFormatException);
    expect(server.calls, [
      'GET $github',
      'GET $githubAsset',
      'GET $cdn',
      'GET $cdn',
    ]);
    expect(opened, isEmpty);
  });

  test('属性：两个来源都检查实际长度和 SHA-256，失败删除临时目录且进度不能完成', () async {
    for (final github in [true, false]) {
      server.githubBody = github ? [githubRelease()] : [];
      final update = (await updates.latest(41))!;
      for (final bytes in [
        <int>[],
        apk.sublist(1),
        [...apk, 1],
        apk.reversed.toList(),
      ]) {
        server.content = bytes;
        server.length = -1;
        final progress = <double>[];
        await expectLater(
          updates.openDownload(update, onProgress: progress.add),
          throwsFormatException,
        );
        expect(progress, isNot(contains(1)));
        expect(root.listSync(), isEmpty);
        expect(opened, isEmpty);
      }
    }
  });

  test('等待授权时复用已校验的文件，拒绝并发请求，授权成功只唤起一次安装', () async {
    final update = (await updates.latest(41))!;
    server.installer = 'permission';
    final active = updates.openDownload(update);
    await expectLater(updates.openDownload(update), throwsStateError);
    expect(await active, 'permission');
    expect(updates.awaitingPermission, isTrue);
    final path = downloaded().path;
    expect(await updates.resumeInstall(), 'permission');
    expect(opened, hasLength(1));
    server.allowed = true;
    server.installer = 'installer';
    expect(await updates.resumeInstall(), 'installer');
    expect(downloaded().path, path);
    expect(opened, hasLength(2));
    expect(updates.awaitingPermission, isFalse);
    await expectLater(updates.resumeInstall(), throwsStateError);
    expect(server.calls, [...firstSources, 'GET $url']);
  });

  test('授权后已篡改的缓存或系统安装异常，均不遗留安装包', () async {
    final update = (await updates.latest(41))!;
    server.installer = 'permission';
    await updates.openDownload(update);
    await downloaded().writeAsBytes(apk.reversed.toList());
    server.allowed = true;
    await expectLater(updates.resumeInstall(), throwsFormatException);
    expect(opened, hasLength(1));
    expect(updates.awaitingPermission, isFalse);
    expect(root.listSync(), isEmpty);
    server.installer = 'failed';
    await expectLater(updates.openDownload(update), throwsFormatException);
    expect(root.listSync(), isEmpty);
  });

  test('只回收旧的专属缓存，保留可能仍在安装的文件及无关目录', () async {
    final update = (await updates.latest(41))!;
    await updates.openDownload(update);
    final first = downloaded();
    final unrelated = await root.createTemp('other-');
    await updates.openDownload(update);
    expect(first.existsSync(), isTrue);
    final later = AndroidUpdates(
      createClient: () => server,
      now: () => DateTime.now().add(const Duration(days: 2)),
    );
    await later.openDownload(update);
    expect(first.existsSync(), isFalse);
    expect(unrelated.existsSync(), isTrue);
    expect(downloaded().existsSync(), isTrue);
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
      server.githubBody = invalid;
      await expectLater(
        updates.latest(41),
        throwsA(isA<GitHubReleaseMissing>()),
        reason: '$invalid',
      );
      expect(server.calls, allSources);
    }
    expect(opened, isEmpty);
  });

  test('备用渠道断网仍能确认 GitHub 正式版不高于本机，撤回后移除提示', () async {
    offlineWorkers([githubRelease(code: 41)]);
    expect(await updates.check(41), isNull);
    expect(server.calls, allSources);
    server.githubBody = [githubRelease()];
    expect((await updates.check(41, manual: true))?.code, 42);
    server.githubBody = [];
    await expectLater(
      updates.check(41, manual: true),
      throwsA(isA<GitHubReleaseMissing>()),
    );
    expect(updates.available, isNull);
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
      server.githubBody = changed;
      await expectLater(
        updates.openDownload(update),
        throwsA(isA<Exception>()),
      );
      expect(server.calls, ['GET $github']);
      expect(opened, isEmpty);
    }
    server.calls.clear();
    server.githubStatus = 429;
    await expectLater(
      updates.openDownload(update),
      throwsA(isA<HttpException>()),
    );
    expect(server.calls, ['GET $github']);
    expect(opened, isEmpty);
  });

  test('GitHub 连接超时、断网、TLS、限流、仓库不可用或 5xx 时仍能获取后台版本', () async {
    for (final cause in [
      TimeoutException('timeout'),
      const SocketException('offline'),
      const HandshakeException('TLS'),
      403,
      404,
      429,
      500,
      503,
    ]) {
      server.calls.clear();
      server.onOpen = (call) {
        if (call != 'GET $github') return;
        if (cause is! int) throw cause;
        server.githubStatus = cause;
      };
      final update = (await updates.latest(41))!;
      expect(update.source, UpdateSource.pages);
      expect(update.code, 42);
      expect(server.calls, firstSources);
    }
    expect(opened, isEmpty);
  });

  test('GitHub 无合格版本仍可由后台独立发版，包括伪造下载地址与遗漏摘要', () async {
    for (final rows in [
      [],
      [
        {...githubRelease(), 'draft': true},
      ],
      [
        githubRelease(
          asset: {'browser_download_url': 'https://other.example/download.apk'},
        ),
      ],
      [
        githubRelease(asset: {'digest': null}),
      ],
      [githubRelease(code: 41)],
      [
        for (var i = 0; i < 10; i++) githubRelease(code: 41),
        githubRelease(code: 100),
      ],
    ]) {
      server.calls.clear();
      server.githubBody = rows;
      final update = (await updates.latest(41))!;
      expect(update.source, UpdateSource.pages);
      expect(update.id, id);
      expect(server.calls, firstSources);
    }
    expect(opened, isEmpty);
  });

  test('GitHub 重定向或未授权不自动跟随，异常响应无法打开下载', () async {
    for (final code in [301, 302, 401]) {
      server.calls.clear();
      server.githubStatus = code;
      await expectLater(updates.latest(41), throwsA(isA<HttpException>()));
      expect(server.calls, ['GET $github']);
    }
    server.githubStatus = 200;
    server.githubBody = {'invalid': true};
    await expectLater(updates.latest(41), throwsFormatException);
    expect(opened, isEmpty);
  });

  test('同一轮静默与手动检查共用请求，静默检查缓存 15 分钟，手动刷新不受限制', () async {
    var clock = DateTime(2026, 12, 1, 12);
    updates = AndroidUpdates(createClient: () => server, now: () => clock);
    server.githubBody = [githubRelease()];
    final pending = updates.check(41);
    expect(identical(pending, updates.check(41, manual: true)), isTrue);
    expect((await pending)?.code, 42);
    expect(updates.available?.code, 42);
    server.githubBody = [githubRelease(code: 43)];
    clock = clock.add(const Duration(minutes: 14, seconds: 59));
    expect((await updates.check(41))?.code, 42);
    expect(server.calls, ['GET $github']);
    clock = clock.add(const Duration(seconds: 1));
    expect((await updates.check(41))?.code, 43);
    server.githubBody = [];
    server.body = {'release': null};
    expect(await updates.check(41, manual: true), isNull);
    expect(updates.available, isNull);
    expect(server.calls, ['GET $github', 'GET $github', ...firstSources]);
    expect(opened, isEmpty);
  });

  final badge = find.byKey(const ValueKey('update-available'));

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
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
    expect(opened, isEmpty);
  }

  testWidgets('进入我的静默查 GitHub，提示新版，取消时保留图标，撤回后消失', (t) async {
    server.githubBody = [githubRelease()];
    await mount(t);
    expect(server.calls, ['GET $github']);
    expect(badge, findsOneWidget);
    expect(t.getSize(badge), const Size.square(24));
    expect(find.bySemanticsLabel(RegExp('有新版本 1.0.2')), findsOneWidget);
    await t.tap(badge);
    await t.pumpAndSettle();
    expect(find.text('发现新版本 1.0.2'), findsOneWidget);
    expect(find.textContaining('GitHub · '), findsOneWidget);
    await t.tap(find.text('取消'));
    await t.pumpAndSettle();
    expect(badge, findsOneWidget);
    server.githubBody = [];
    server.body = {'release': null};
    await t.tap(find.text('检查更新'));
    await t.pumpAndSettle();
    expect(badge, findsNothing);
    expect(find.text('暂无可用更新'), findsOneWidget);
    expect(server.calls, ['GET $github', 'GET $github', ...firstSources]);
    expect(opened, isEmpty);
  });

  testWidgets('GitHub 版本在确认下载前撤回时不再亮标', (t) async {
    server.githubBody = [githubRelease()];
    await mount(t);
    await t.tap(find.text('检查更新'));
    await t.pumpAndSettle();
    server.githubBody = [];
    await t.tap(find.text('立即更新'));
    await t.pumpAndSettle();
    expect(badge, findsNothing);
    expect(find.text('此版本已下架，请重新检查更新'), findsOneWidget);
    expect(opened, isEmpty);
  });

  testWidgets('同一构建号、草稿和预发布不亮标', (t) async {
    server.githubBody = [
      githubRelease(code: 41),
      {...githubRelease(), 'draft': true},
      {...githubRelease(), 'prerelease': true},
    ];
    server.body = {'release': null};
    await mount(t);
    expect(badge, findsNothing);
    expect(server.calls, firstSources);
  });

  testWidgets('GitHub 暂无合格版本时说明原因，与已是最新区分', (t) async {
    offlineWorkers([]);
    await mount(t);
    expect(badge, findsNothing);
    expect(server.calls, allSources);
    await t.tap(find.text('检查更新'));
    await t.pumpAndSettle();
    expect(find.text('GitHub 暂无可用版本，备用服务暂时无法连接'), findsOneWidget);
    expect(find.text('暂无可用更新'), findsNothing);
    expect(server.calls, [...allSources, ...allSources]);
    expect(opened, isEmpty);
  });

  testWidgets('后台也能触发更新图标，取消不下载，确认后触发应用内更新', (t) async {
    final spy = _DownloadSpy(server);
    updates = spy;
    await mount(t);
    expect(server.calls, firstSources);
    expect(badge, findsOneWidget);
    for (final action in ['取消', '立即更新']) {
      await t.tap(find.text('检查更新'));
      await t.pumpAndSettle();
      expect(find.text('发现新版本 1.0.2'), findsOneWidget);
      expect(find.textContaining('优化打卡'), findsOneWidget);
      expect(opened, isEmpty);
      expect(find.textContaining('浏览器'), findsNothing);
      expect(spy.requested, isEmpty);
      await t.tap(find.text(action));
      await t.pumpAndSettle();
    }
    expect(server.calls, [for (var i = 0; i < 3; i++) ...firstSources]);
    expect(spy.requested.single.id, id);
    expect(spy.requested.single.sha256, hash);
  });

  testWidgets('确认后显示下载进度，从安装授权页返回只续装一次，不再下载', (t) async {
    final spy = _DownloadSpy(server)..downloading = Completer<void>();
    server.githubBody = [githubRelease()];
    updates = spy;
    await mount(t);
    await t.tap(find.text('检查更新'));
    await t.pumpAndSettle();
    await t.tap(find.text('立即更新'));
    await t.pumpAndSettle();
    expect(find.textContaining('42%'), findsOneWidget);
    await t.tap(find.textContaining('42%'));
    await t.pump();
    expect(spy.requested, hasLength(1));
    spy.downloading!.complete();
    await t.pumpAndSettle();
    expect(spy.awaitingPermission, isTrue);
    for (var i = 0; i < 2; i++) {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
    }
    expect(spy.resumed, 1);
    expect(spy.requested, hasLength(1));
    expect(find.text('检查更新'), findsOneWidget);
    expect(server.calls, ['GET $github', 'GET $github']);
  });

  testWidgets('检查期间重复点按不会并发请求，超时释放后可以重试', (t) async {
    server.hang = true;
    await mount(t);
    expect(badge, findsNothing);
    await t.tap(find.text('检查更新'));
    await t.pump();
    await t.tap(find.text('正在检查更新…'));
    expect(server.calls, hasLength(1));
    await t.pump(const Duration(seconds: 5));
    expect(server.calls, firstSources);
    expect(server.closed, 1);
    expect(find.text('正在检查更新…'), findsOneWidget);
    await t.pump(const Duration(seconds: 4));
    expect(server.calls, allSources);
    expect(server.closed, 2);
    expect(find.text('正在检查更新…'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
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
    expect(server.closed, 5);
    expect(badge, findsNothing);
    expect(opened, isEmpty);
  });
}
