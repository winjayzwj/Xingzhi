import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingzhi/core/data/data_file_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('xingzhi/data');
  final bus = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    bus.setMockMethodCallHandler(channel, null);
  });
  Future<String?> save({
    String name = '备份.json',
    String mime = 'application/json',
    String text = '{}',
  }) =>
      DataFileService().saveText(filename: name, mimeType: mime, content: text);
  Matcher code(String code) =>
      throwsA(isA<PlatformException>().having((e) => e.code, 'code', code));

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    test('$platform 读写互斥且取消、失败、成功后均释放', () async {
      debugDefaultTargetPlatformOverride = platform;
      for (final pick in [false, true]) {
        for (final outcome in [null, '行止', Exception()]) {
          final gate = Completer<String?>();
          bus.setMockMethodCallHandler(channel, (call) async {
            await gate.future;
            if (outcome is Exception) throw PlatformException(code: 'probe');
            return outcome;
          });
          final first = pick ? DataFileService().pickText() : save();
          await expectLater(DataFileService().pickText(), code('busy'));
          await expectLater(save(), code('busy'));
          gate.complete();
          if (outcome is Exception) {
            await expectLater(first, code('probe'));
          } else {
            expect(await first, outcome);
          }
        }
      }
    });
  }

  test('无效文件名、MIME 与越界 UTF-8 输入在进入平台前拒绝', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    var calls = 0;
    bus.setMockMethodCallHandler(channel, (call) async {
      calls++;
      return null;
    });
    for (final bad in [
      '/',
      '\\',
      '\x7f',
      for (var i = 0; i < 32; i++) String.fromCharCode(i),
    ]) {
      await expectLater(save(name: 'A$bad.txt'), throwsArgumentError);
      await expectLater(save(mime: 'text/x${bad}a'), throwsArgumentError);
    }
    for (final char in ['字', '🌙']) {
      final width = char == '字' ? 3 : 4;
      final text = char * (DataFileService.maxFileBytes ~/ width);
      await expectLater(save(text: text + char), code('file_too_large'));
      expect(calls, 0);
      await save(text: text);
      expect(calls, 1);
      calls = 0;
    }
  });
}
