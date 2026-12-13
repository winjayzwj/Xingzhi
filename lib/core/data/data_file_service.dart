import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// User-selected UTF-8 files only; no path or clipboard fallback.
class DataFileService {
  DataFileService();

  static const maxFileBytes = 10 * 1024 * 1024;
  static const _channel = MethodChannel('xingzhi/data');
  static bool _busy = false;

  Future<String?> saveText({
    required String filename,
    required String content,
    required String mimeType,
  }) async {
    _checkPlatform();
    final name = filename.trim();
    if (name.isEmpty ||
        name == '.' ||
        name == '..' ||
        RegExp(r'[/\\\x00-\x1f\x7f]').hasMatch(name)) {
      throw ArgumentError.value(filename, 'filename', 'must be a file name');
    }
    final mimeMatch = RegExp(r'^[\w!#$&^.+-]+/[\w!#$&^.+-]+$')
        .firstMatch(mimeType);
    if (mimeMatch == null || mimeMatch.end != mimeType.length) {
      throw ArgumentError.value(mimeType, 'mimeType', 'must be a MIME type');
    }
    _checkSize(content);
    return _run(
      () => _channel.invokeMethod<String>('saveText', {
        'filename': name,
        'content': content,
        'mimeType': mimeType,
      }),
    );
  }

  Future<String?> pickText() async {
    _checkPlatform();
    return _run(() async {
      final text = await _channel.invokeMethod<String>('pickText');
      if (text != null) _checkSize(text);
      return text;
    });
  }

  static void _checkPlatform() {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      throw UnsupportedError('文件保存和选择仅支持 Android / iOS');
    }
  }

  static void _checkSize(String text) {
    if (text.length > maxFileBytes || utf8.encode(text).length > maxFileBytes) {
      throw PlatformException(code: 'file_too_large', message: '文件不能超过 10 MiB');
    }
  }

  static Future<String?> _run(Future<String?> Function() action) async {
    if (_busy) {
      throw PlatformException(code: 'busy', message: '请先完成当前文件操作');
    }
    _busy = true;
    try {
      return await action();
    } finally {
      _busy = false;
    }
  }
}
