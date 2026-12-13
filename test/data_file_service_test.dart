import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingzhi/core/data/data_file_service.dart';

String _ascii(int bytes) =>
    String.fromCharCodes(Uint8List(bytes)..fillRange(0, bytes, 120));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('xingzhi/data');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;
  late DataFileService service;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    calls = [];
    service = DataFileService();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test(
    'save passes exact Unicode text and MIME and returns displayable filename',
    () async {
      const content = '习惯,备注\r\n阅读,"中文、emoji 📚\n第二行"';
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return '行止备份 (1).csv';
      });
      expect(
        await service.saveText(
          filename: ' 行止备份.csv ',
          content: content,
          mimeType: 'text/csv',
        ),
        '行止备份 (1).csv',
      );
      expect(calls.single.method, 'saveText');
      expect(calls.single.arguments, {
        'filename': '行止备份.csv',
        'content': content,
        'mimeType': 'text/csv',
      });
    },
  );

  test('iOS uses the same real file bridge', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await service.saveText(
      filename: 'backup.json',
      content: '{}',
      mimeType: 'application/json',
    );
    expect(calls.single.method, 'saveText');
    expect((calls.single.arguments as Map)['mimeType'], 'application/json');
  });

  test('both picker cancellations return null', () async {
    expect(await service.pickText(), isNull);
    expect(
      await service.saveText(
        filename: 'backup.json',
        content: '{}',
        mimeType: 'application/json',
      ),
      isNull,
    );
    expect(calls.map((c) => c.method), ['pickText', 'saveText']);
    expect(calls.first.arguments, isNull);
  });

  test('pick returns UTF-8 text verbatim, including empty text', () async {
    const content = '{"名字":"阅读📚","备注":"换行\\n"}\n';
    messenger.setMockMethodCallHandler(channel, (call) async => content);
    expect(await service.pickText(), content);
    messenger.setMockMethodCallHandler(channel, (call) async => '');
    expect(await service.pickText(), '');
  });

  test('invalid names and MIME never invoke native file selection', () async {
    for (final name in [
      '',
      '  ',
      '.',
      '..',
      '../backup.json',
      '/backup.json',
      r'folder\backup.json',
      'bad\u0000.json',
    ]) {
      await expectLater(
        service.saveText(
          filename: name,
          content: '{}',
          mimeType: 'application/json',
        ),
        throwsArgumentError,
      );
    }
    for (final mime in [
      '',
      'json',
      '*/*',
      'application/json\n',
      'application/json; charset=utf-8',
    ]) {
      await expectLater(
        service.saveText(
          filename: 'backup.json',
          content: '{}',
          mimeType: mime,
        ),
        throwsArgumentError,
      );
    }
    expect(calls, isEmpty);
  });

  test(
    '10 MiB is accepted and larger saves fail before calling native',
    () async {
      final limit = DataFileService.maxFileBytes;
      await service.saveText(
        filename: 'limit.txt',
        content: _ascii(limit),
        mimeType: 'text/plain',
      );
      expect(calls, hasLength(1));
      await expectLater(
        service.saveText(
          filename: 'large.txt',
          content: _ascii(limit + 1),
          mimeType: 'text/plain',
        ),
        throwsA(
          isA<PlatformException>().having(
            (e) => e.code,
            'code',
            'file_too_large',
          ),
        ),
      );
      expect(calls, hasLength(1));
    },
  );

  test('size is UTF-8 bytes, not Unicode character count', () async {
    final count = DataFileService.maxFileBytes ~/ 3 + 1;
    final chinese = String.fromCharCodes(
      Uint16List(count)..fillRange(0, count, 0x4e2d),
    );
    expect(chinese.length, lessThan(DataFileService.maxFileBytes));
    await expectLater(
      service.saveText(
        filename: 'large.txt',
        content: chinese,
        mimeType: 'text/plain',
      ),
      throwsA(
        isA<PlatformException>().having(
          (e) => e.code,
          'code',
          'file_too_large',
        ),
      ),
    );
    expect(calls, isEmpty);
  });

  test(
    'oversize native pick response is rejected and the next operation can run',
    () async {
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => _ascii(DataFileService.maxFileBytes + 1),
      );
      await expectLater(
        service.pickText(),
        throwsA(
          isA<PlatformException>().having(
            (e) => e.code,
            'code',
            'file_too_large',
          ),
        ),
      );
      messenger.setMockMethodCallHandler(channel, (call) async => '{}');
      expect(await service.pickText(), '{}');
    },
  );

  test(
    'native I/O and encoding errors are preserved without returning fake data',
    () async {
      for (final code in ['file_io', 'invalid_encoding', 'file_too_large']) {
        messenger.setMockMethodCallHandler(channel, (call) async {
          throw PlatformException(code: code, message: '所选文件无法读取');
        });
        await expectLater(
          service.pickText(),
          throwsA(isA<PlatformException>().having((e) => e.code, 'code', code)),
        );
      }
      messenger.setMockMethodCallHandler(channel, (call) async => 'ok');
      expect(
        await service.saveText(
          filename: 'ok.txt',
          content: '',
          mimeType: 'text/plain',
        ),
        'ok',
      );
    },
  );

  test('concurrent operations across service instances are rejected until completion', () async {
    final selected = Completer<String?>();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return selected.future;
    });
    final first = service.pickText();
    await expectLater(
      DataFileService().saveText(
        filename: 'backup.json',
        content: '{}',
        mimeType: 'application/json',
      ),
      throwsA(isA<PlatformException>().having((e) => e.code, 'code', 'busy')),
    );
    selected.complete(null);
    expect(await first, isNull);
    expect(calls, hasLength(1));
    messenger.setMockMethodCallHandler(channel, (call) async => 'ready');
    expect(await DataFileService().pickText(), 'ready');
  });

  test(
    'missing platform implementation is surfaced and releases the busy gate',
    () async {
      messenger.setMockMethodCallHandler(channel, null);
      await expectLater(
        service.pickText(),
        throwsA(isA<MissingPluginException>()),
      );
      messenger.setMockMethodCallHandler(channel, (call) async => '{}');
      expect(await service.pickText(), '{}');
    },
  );

  test(
    'desktop platforms throw UnsupportedError and never use the clipboard',
    () async {
      for (final platform in [
        TargetPlatform.macOS,
        TargetPlatform.windows,
        TargetPlatform.linux,
      ]) {
        debugDefaultTargetPlatformOverride = platform;
        await expectLater(service.pickText(), throwsUnsupportedError);
        await expectLater(
          service.saveText(
            filename: 'backup.json',
            content: '{}',
            mimeType: 'application/json',
          ),
          throwsUnsupportedError,
        );
      }
      expect(calls, isEmpty);
    },
  );
}
