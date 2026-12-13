import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

typedef InstalledVersion = ({String name, int code});
typedef AndroidRelease = ({
  UpdateSource source,
  String id,
  String version,
  int code,
  String notes,
  int size,
  String sha256,
});

enum UpdateSource {
  github(
    'https://api.github.com/repos/winjayzwj/Xingzhi/releases?per_page=10',
    5,
  ),
  pages('https://xingzhi-releases-winjayzwj.pages.dev/api/apps/xiaoxiguan', 4),
  worker('https://xiaoxiguan.winjayzwj.workers.dev/api/android', 3);

  const UpdateSource(this.api, this.seconds);
  final String api;
  final int seconds;
}

class GitHubReleaseMissing implements Exception {
  const GitHubReleaseMissing();
}

class AndroidUpdates {
  AndroidUpdates({this.createClient = HttpClient.new, this.now = DateTime.now});

  final DateTime Function() now;
  Future<AndroidRelease?>? _pending;
  DateTime? _checkedAt;
  AndroidRelease? _available;

  AndroidRelease? get available => _available;

  // Keep the last confirmed result across tab changes. A tap can join an
  // automatic check, but never waits for the background refresh interval.
  Future<AndroidRelease?> check(int installedCode, {bool manual = false}) {
    if (_pending case final request?) return request;
    final time = now();
    final age = _checkedAt == null ? null : time.difference(_checkedAt!);
    if (!manual &&
        age != null &&
        !age.isNegative &&
        age < const Duration(minutes: 15)) {
      return Future.value(_available);
    }
    _checkedAt = time;
    return _pending = latest(installedCode)
        .then((release) {
          _available = release;
          return release;
        })
        .whenComplete(() {
          _pending = null;
        });
  }

  final HttpClient Function() createClient;
  static const _maxApk = 64 * 1024 * 1024;
  static const _system = MethodChannel('xingzhi/system');
  static final _uuid = RegExp(r'^[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}$');

  Future<InstalledVersion> installed() async {
    final info = await _system.invokeMapMethod<String, dynamic>(
      'getAppVersion',
    );
    if (info case {'name': String name, 'code': int code}
        when name.isNotEmpty && code > 0) {
      return (name: name, code: code);
    }
    throw const FormatException('无法读取本机版本');
  }

  static bool _unavailable(Object error) =>
      error is SocketException ||
      error is TimeoutException ||
      error is TlsException ||
      error is _Unavailable;

  // Requests contain no user data or credentials.
  Future<T> _request<T, S>(
    Iterable<S> sources,
    Future<T> Function(S) send,
  ) async {
    for (final source in sources) {
      try {
        return await send(source);
      } catch (error) {
        // A withdrawal, a redirect or invalid metadata is a decision, not an outage.
        if (source == sources.last || !_unavailable(error)) {
          rethrow;
        }
      }
    }
    throw StateError('缺少更新地址');
  }

  Future<T> _send<T>(
    UpdateSource source,
    String method,
    String suffix,
    Future<T> Function(HttpClientResponse) read,
  ) async {
    final client = createClient();
    Future<T> send() async {
      final request = await client.openUrl(
        method,
        Uri.parse('${source.api}$suffix'),
      );
      request.followRedirects = false;
      if (source == UpdateSource.github) {
        request.headers.set('User-Agent', 'Xingzhi-Android');
        request.headers.set('Accept', 'application/vnd.github+json');
      }
      final response = await request.close();
      final status = response.statusCode;
      if (status >= 500 ||
          source == UpdateSource.github &&
              const {403, 404, 429}.contains(status)) {
        throw _Unavailable(status);
      }
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('HTTP ${response.statusCode}');
      }
      return read(response);
    }

    try {
      return await send().timeout(Duration(seconds: source.seconds));
    } finally {
      client.close(force: true);
    }
  }

  Future<dynamic> _json(HttpClientResponse response, int limit) async {
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response) {
      if (bytes.length + chunk.length > limit) {
        throw const FormatException('版本信息过长');
      }
      bytes.add(chunk);
    }
    return jsonDecode(utf8.decode(bytes.takeBytes()));
  }

  Future<AndroidRelease?> latest(int installedCode) async {
    var missing = false;
    var githubCurrent = false;
    try {
      final release = await _github();
      if (release.code > installedCode) return release;
      githubCurrent = true;
    } on GitHubReleaseMissing {
      missing = true;
      if (_available?.source == UpdateSource.github) _available = null;
    } catch (error) {
      if (!_unavailable(error)) rethrow;
    }

    // The management console can publish independently of GitHub.
    try {
      return await _request<AndroidRelease?, UpdateSource>(
        const [UpdateSource.pages, UpdateSource.worker],
        (source) async {
          final api = source.api;
          final body = await _send(
            source,
            'GET',
            '/latest',
            (r) => _json(r, 32 * 1024),
          );
          if (body case {'release': null}) return null;
          if (body case {
            'release': {
              'version': String version,
              'versionCode': int code,
              'notes': String notes,
              'size': int size,
              'sha256': String sha256,
              'downloadUrl': String url,
            },
          }) {
            final id = url.substring(url.lastIndexOf('/') + 1);
            if (_uuid.hasMatch(id) &&
                url == '$api/download/$id' &&
                RegExp(r'^[0-9]+\.[0-9]+\.[0-9]+$').hasMatch(version) &&
                code > 0 &&
                code <= 2100000000 &&
                size > 0 &&
                size <= _maxApk &&
                RegExp(r'^[a-f0-9]{64}$').hasMatch(sha256)) {
              if (code <= installedCode) return null;
              return (
                source: source,
                id: id,
                version: version,
                code: code,
                notes: notes,
                size: size,
                sha256: sha256,
              );
            }
          }
          throw const FormatException('版本信息无效');
        },
      );
    } catch (error) {
      if (_unavailable(error)) {
        // A valid GitHub release remains authoritative if the backup is offline.
        if (githubCurrent) return null;
        if (missing) throw const GitHubReleaseMissing();
      }
      rethrow;
    }
  }

  // Only stable, explicitly named ARM64 releases in this repository are eligible.
  Future<AndroidRelease> _github() async {
    final rows = await _send(
      UpdateSource.github,
      'GET',
      '',
      (r) => _json(r, 2 * 1024 * 1024),
    );
    if (rows is! List) throw const FormatException('GitHub 版本信息无效');
    const base = 'https://github.com/winjayzwj/Xingzhi/releases/download';
    final pattern = RegExp(
      r'^android-v([0-9]+\.[0-9]+\.[0-9]+)-([1-9][0-9]{0,9})$',
    );
    AndroidRelease? best;
    for (final row in rows.take(10)) {
      if (row case {
        'draft': false,
        'prerelease': false,
        'tag_name': String tag,
        'assets': List assets,
      }) {
        final match = pattern.firstMatch(tag);
        if (match == null) continue;
        final version = match[1]!;
        final code = int.parse(match[2]!);
        if (version.length > 32 ||
            code > 2100000000 ||
            code <= (best?.code ?? 0)) {
          continue;
        }
        final filename = 'SmallHabits-$version-$code-arm64.apk';
        for (final asset in assets) {
          if (asset
              case {
                'id': int id,
                'state': 'uploaded',
                'name': String name,
                'size': int size,
                'digest': String digest,
                'browser_download_url': String url,
              }
              when id > 0 &&
                  name == filename &&
                  url == '$base/$tag/$filename' &&
                  size > 0 &&
                  size <= _maxApk &&
                  RegExp(r'^sha256:[0-9a-f]{64}$').hasMatch(digest)) {
            final notes = row['body'] is String
                ? (row['body'] as String).trim()
                : '';
            best = (
              source: UpdateSource.github,
              id: id.toString(),
              version: version,
              code: code,
              notes: notes.isEmpty
                  ? '更新至 $version'
                  : String.fromCharCodes(notes.runes.take(2000)),
              size: size,
              sha256: digest.substring(7),
            );
            break;
          }
        }
      }
    }
    return best ?? (throw const GitHubReleaseMissing());
  }

  bool _updating = false;
  ({File file, AndroidRelease release})? _waiting;
  bool get awaitingPermission => _waiting != null;

  Future<String> openDownload(
    AndroidRelease release, {
    void Function(double)? onProgress,
  }) async {
    if (_updating) throw StateError('正在更新');
    _updating = true;
    try {
      // A new confirmation supersedes any earlier permission prompt. The
      // previous file hasn't been handed off to the package installer yet.
      if (_waiting case final pending?) {
        _waiting = null;
        await _discard(pending.file.parent);
      }
      if (release.size <= 0 ||
          release.size > _maxApk ||
          !RegExp(r'^[a-f0-9]{64}$').hasMatch(release.sha256)) {
        throw const FormatException('安装包信息无效');
      }
      final sources = await _sources(release);
      final file = await _newFile();
      try {
        var percent = 0;
        onProgress?.call(0);
        await _request(
          sources,
          (url) => _download(url, release, file, (bytes) {
            final value = bytes * 100 ~/ release.size;
            if (value > percent && value < 100) {
              percent = value;
              onProgress?.call(value / 100);
            }
          }),
        );
        onProgress?.call(1);
        return await _install(file, release);
      } catch (_) {
        await _discard(file.parent);
        rethrow;
      }
    } finally {
      _updating = false;
    }
  }

  Future<List<Uri>> _sources(AndroidRelease release) async {
    if (release.source == UpdateSource.github) {
      try {
        final current = await _github();
        if (release != current) throw const FormatException('GitHub 版本已变更');
      } catch (error) {
        if (_available == release &&
            (error is GitHubReleaseMissing || error is FormatException)) {
          _available = null;
          _checkedAt = null;
        }
        rethrow;
      }
      final build = '${release.version}-${release.code}';
      return [
        Uri.parse(
          'https://api.github.com/repos/winjayzwj/Xingzhi/releases/assets/${release.id}',
        ),
        Uri.parse(
          'https://github.com/winjayzwj/Xingzhi/releases/download/android-v$build/SmallHabits-$build-arm64.apk',
        ),
      ];
    }
    if (!_uuid.hasMatch(release.id)) throw const FormatException('下载地址无效');
    final other = release.source == UpdateSource.pages
        ? UpdateSource.worker
        : UpdateSource.pages;
    return [
      for (final source in [release.source, other])
        Uri.parse('${source.api}/download/${release.id}'),
    ];
  }

  static Uri _cdn(String? location) {
    final uri = location == null ? null : Uri.tryParse(location);
    if (uri == null ||
        uri.scheme != 'https' ||
        !const {
          'release-assets.githubusercontent.com',
          'objects.githubusercontent.com',
          'github-releases.githubusercontent.com',
        }.contains(uri.host) ||
        !location!.startsWith('https://${uri.host}/') ||
        uri.hasFragment) {
      throw const FormatException('安装包下载地址无效');
    }
    return uri;
  }

  Future<void> _download(
    Uri url,
    AndroidRelease release,
    File file,
    void Function(int) progress,
  ) async {
    final github = release.source == UpdateSource.github;
    const connect = Duration(seconds: 10);
    for (var redirects = 0; ; redirects++) {
      final client = createClient();
      try {
        final request = await client.openUrl('GET', url).timeout(connect);
        request.followRedirects = false;
        request.headers.set('User-Agent', 'Xingzhi-Android');
        request.headers.set('Accept', 'application/octet-stream');
        request.headers.set('Accept-Encoding', 'identity');
        final response = await request.close().timeout(connect);
        final status = response.statusCode;
        if (github && const {301, 302, 303, 307, 308}.contains(status)) {
          if (redirects >= 2) throw const FormatException('安装包下载跳转过多');
          url = _cdn(response.headers.value(HttpHeaders.locationHeader));
          continue;
        }
        if (status != HttpStatus.ok) {
          if (status >= 500 ||
              github && const {403, 404, 406, 429}.contains(status)) {
            throw _Unavailable(status);
          }
          throw _DownloadRejected(status);
        }
        if ((response.contentLength != -1 &&
                response.contentLength != release.size) ||
            (!github &&
                response.headers.value(HttpHeaders.etagHeader) !=
                    '"${release.sha256}"')) {
          throw const FormatException('安装包已变更');
        }
        final bytes = _save(response, file, release.size, progress);
        final digest = await sha256.bind(bytes).single;
        if (digest.toString() != release.sha256) {
          throw const FormatException('安装包校验失败，请重新检查更新');
        }
        return;
      } on HttpException catch (error) {
        if (error is _DownloadRejected || error is _Unavailable) rethrow;
        // The transport may close before all response bytes have arrived.
        throw const SocketException('下载连接中断');
      } finally {
        client.close(force: true);
      }
    }
  }

  Stream<List<int>> _save(
    HttpClientResponse response,
    File file,
    int size,
    void Function(int) progress,
  ) async* {
    final output = await file.open(mode: FileMode.write);
    final timer = Stopwatch()..start();
    var bytes = 0;
    try {
      await for (final chunk in response.timeout(const Duration(seconds: 20))) {
        if (timer.elapsed > const Duration(minutes: 10)) {
          throw TimeoutException('下载超时');
        }
        bytes += chunk.length;
        if (bytes > size) throw const FormatException('安装包大小不符');
        await output.writeFrom(chunk);
        yield chunk;
        progress(bytes);
      }
      if (bytes != size) throw const FormatException('安装包不完整');
    } finally {
      await output.close();
    }
  }

  Future<File> _newFile() async {
    final path = await _system.invokeMethod<String>('getUpdateDirectory');
    if (path == null || !path.startsWith('/') || path == '/') {
      throw const FormatException('无法创建更新目录');
    }
    final root = await Directory(path).create(recursive: true);
    const prefix = 'xingzhi-update-';
    // The system installer may still be reading a file after hand-off.
    final cutoff = now().subtract(const Duration(days: 1));
    await for (final item in root.list(followLinks: false)) {
      if (item is Directory &&
          item.path.startsWith('${root.path}/$prefix') &&
          item.path != _waiting?.file.parent.path &&
          (await item.stat()).modified.isBefore(cutoff)) {
        await _discard(item);
      }
    }
    final tmp = await root.createTemp(prefix);
    return File('${tmp.path}/update.apk');
  }

  Future<void> _discard(Directory dir) async {
    try {
      await dir.delete(recursive: true);
    } on FileSystemException {
      // Android may already have evicted the cached file.
    }
  }

  Future<String> _install(File file, AndroidRelease release) async {
    final result = await _system.invokeMethod<String>('installUpdate', {
      'path': file.path,
      'version': release.version,
      'code': release.code,
      'sha256': release.sha256,
    });
    if (result != 'installer' && result != 'permission') {
      throw const FormatException('无法打开安装程序');
    }
    _waiting = result == 'permission' ? (file: file, release: release) : null;
    return result!;
  }

  Future<String> resumeInstall() async {
    final pending = _waiting;
    if (_updating || pending == null) throw StateError('没有待安装的更新');
    _updating = true;
    try {
      if (await _system.invokeMethod<bool>('canInstallUpdates') != true) {
        return 'permission';
      }
      final file = pending.file;
      if (await file.length() != pending.release.size ||
          (await sha256.bind(file.openRead()).single).toString() !=
              pending.release.sha256) {
        throw const FormatException('安装包已变更，请重新下载');
      }
      return await _install(file, pending.release);
    } catch (_) {
      _waiting = null;
      await _discard(pending.file.parent);
      rethrow;
    } finally {
      _updating = false;
    }
  }
}

class _Unavailable extends HttpException {
  _Unavailable(int status) : super('HTTP $status');
}

class _DownloadRejected extends HttpException {
  _DownloadRejected(int status) : super('HTTP $status');
}
