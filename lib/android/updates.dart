import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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
  Future<T> _request<T>(
    Iterable<UpdateSource> sources,
    Future<T> Function(UpdateSource) send,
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
      return await _request<AndroidRelease?>(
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
                size <= 64 * 1024 * 1024 &&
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
                  size <= 64 * 1024 * 1024 &&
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

  Future<void> openDownload(AndroidRelease release) async {
    // Recheck the selected file after confirmation. Only pass typed identifiers to Android.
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
      final opened = await _system.invokeMethod<bool>('openGitHubDownload', {
        'version': release.version,
        'code': release.code,
      });
      if (opened != true) throw const HttpException('无法打开浏览器');
      return;
    }
    if (!_uuid.hasMatch(release.id)) throw const FormatException('下载地址无效');
    final other = release.source == UpdateSource.pages
        ? UpdateSource.worker
        : UpdateSource.pages;
    final selected = await _request(
      [release.source, other],
      (source) =>
          _send(source, 'HEAD', '/download/${release.id}', (response) async {
            if (response.contentLength != release.size ||
                response.headers.value(HttpHeaders.etagHeader) !=
                    '"${release.sha256}"') {
              throw const FormatException('安装包已变更');
            }
            return source;
          }),
    );
    final opened = await _system.invokeMethod<bool>('openUpdateDownload', {
      'id': release.id,
      'legacy': selected == UpdateSource.worker,
    });
    if (opened != true) throw const HttpException('无法打开浏览器');
  }
}

class _Unavailable extends HttpException {
  _Unavailable(int status) : super('HTTP $status');
}
