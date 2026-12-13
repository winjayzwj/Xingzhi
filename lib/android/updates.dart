import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';

typedef InstalledVersion = ({String name, int code});
typedef AndroidRelease = ({
  bool legacy,
  String id,
  String version,
  int code,
  String notes,
  int size,
  String sha256,
});

class AndroidUpdates {
  const AndroidUpdates({this.createClient = HttpClient.new});

  final HttpClient Function() createClient;
  static const _system = MethodChannel('xingzhi/system');
  static const _public =
      'https://xingzhi-releases-winjayzwj.pages.dev/api/apps/xiaoxiguan';
  static const _legacy = 'https://xiaoxiguan.winjayzwj.workers.dev/api/android';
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

  // Only called on explicit user actions. Neither request carries local data.
  Future<T> _request<T>(
    String method,
    String path,
    Future<T> Function(HttpClientResponse, bool legacy) read, {
    bool legacy = false,
  }) async {
    try {
      return await _send(method, path, read, legacy);
    } catch (error) {
      // Never retry invalid metadata, redirects, withdrawals or client errors.
      if (error is! SocketException &&
          error is! TimeoutException &&
          error is! TlsException &&
          error is! _Unavailable) {
        rethrow;
      }
      return _send(method, path, read, !legacy);
    }
  }

  Future<T> _send<T>(
    String method,
    String path,
    Future<T> Function(HttpClientResponse, bool legacy) read,
    bool legacy,
  ) async {
    final base = legacy ? _legacy : _public;
    final client = createClient();
    Future<T> send() async {
      final request = await client.openUrl(method, Uri.parse('$base/$path'));
      request.followRedirects = false;
      final response = await request.close();
      if (response.statusCode >= 500) throw _Unavailable(response.statusCode);
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('HTTP ${response.statusCode}');
      }
      return read(response, legacy);
    }

    try {
      return await send().timeout(const Duration(seconds: 5));
    } finally {
      client.close(force: true);
    }
  }

  Future<AndroidRelease?> latest(int installedCode) =>
      _request('GET', 'latest', (response, legacy) async {
        final api = legacy ? _legacy : _public;
        final bytes = BytesBuilder(copy: false);
        await for (final chunk in response) {
          if (bytes.length + chunk.length > 32 * 1024) {
            throw const FormatException('版本信息过长');
          }
          bytes.add(chunk);
        }
        final body = jsonDecode(utf8.decode(bytes.takeBytes()));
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
              legacy: legacy,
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
      });

  Future<void> openDownload(AndroidRelease release) async {
    // The active release may have changed while the dialog was open.
    if (!_uuid.hasMatch(release.id)) throw const FormatException('下载地址无效');
    final legacy = await _request('HEAD', 'download/${release.id}', (
      response,
      usedLegacy,
    ) async {
      if (response.contentLength != release.size ||
          response.headers.value(HttpHeaders.etagHeader) !=
              '"${release.sha256}"') {
        throw const FormatException('安装包已变更');
      }
      return usedLegacy;
    }, legacy: release.legacy);
    final opened = await _system.invokeMethod<bool>('openUpdateDownload', {
      'id': release.id,
      'legacy': legacy,
    });
    if (opened != true) throw const HttpException('无法打开浏览器');
  }
}

class _Unavailable extends HttpException {
  _Unavailable(int status) : super('HTTP $status');
}
