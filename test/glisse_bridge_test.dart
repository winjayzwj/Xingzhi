import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:xingzhi/app/app_state.dart';
import 'package:xingzhi/app/glisse_app.dart';
import 'package:xingzhi/core/data/data_file_service.dart';
import 'package:xingzhi/core/database/app_database.dart';
import 'package:xingzhi/domain/cycle.dart';

import 'silent_notifications.dart';

class _Files extends DataFileService {
  String? saved;
  String? selected;

  @override
  Future<String?> pickText() async => selected;

  @override
  Future<String?> saveText({
    required String filename,
    required String content,
    required String mimeType,
  }) async {
    saved = content;
    return filename;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  late Directory directory;
  late AppState state;
  late GlisseBridge bridge;
  late _Files files;
  late SilentNotifications notifications;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('xingzhi-glisse-test-');
    await databaseFactory.setDatabasesPath(directory.path);
    notifications = SilentNotifications();
    state = AppState(notifications: notifications);
    await state.initialize();
    expect(state.errorMessage, isNull);
    files = _Files();
    bridge = GlisseBridge(state, files: files);
  });

  tearDown(() async {
    state.dispose();
    await AppDatabase.instance.close();
    await directory.delete(recursive: true);
  });

  Future<int> create() async => (await bridge.execute('saveHabit', {
    'habit': {'name': '阅读', 'type': 'goal', 'period': 'daily', 'target': 2},
    'reminders': [
      {'minuteOfDay': 540, 'enabled': false},
    ],
  })) as int;

  test('自选图标经旧客户端改名、重启、追加恢复后保留，显式重置恢复自动', () async {
    const row = {'name': '自习', 'type': 'goal', 'period': 'daily', 'target': 2};
    const date = {
      'id': 'exam',
      'date': '2028-01-01',
      'title': '考试',
      'pinned': false,
      'remind': false,
    };
    final id = await bridge.execute('saveHabit', {
      'habit': {...row, 'iconId': 'reading'},
    });
    await state.updatePlanner({
      'op': 'saveDate',
      'item': {...date, 'iconId': 'sleep'},
    });
    await bridge.execute('saveHabit', {
      'habit': {...row, 'id': id, 'name': '晚自习'},
    });
    await bridge.execute('planner', {
      'op': 'saveDate',
      'item': {...date, 'title': '期末考试'},
    });
    await AppDatabase.instance.close();
    await state.initialize();
    expect(state.habits.single.iconId, 'reading');
    expect(state.planner['dates'].single['iconId'], 'sleep');
    await bridge.execute('exportJson', {});
    files.selected = files.saved;
    await bridge.execute('pickBackup', {});
    await bridge.execute('importBackup', {});
    expect(state.habits.map((h) => h.iconId), ['reading', 'reading']);
    expect(state.planner['dates'].map((d) => d['iconId']), ['sleep', 'sleep']);
    await state.updateHabit(habit: state.habits.first.copyWith(iconId: null));
    await state.updatePlanner({
      'op': 'saveDate',
      'item': {...date, 'iconId': null},
    });
    await AppDatabase.instance.close();
    await state.initialize();
    expect(state.habits.map((h) => h.iconId), [null, 'reading']);
    expect(state.planner['dates'].map((d) => d['iconId']), [null, 'sleep']);
  });

  test('倒数日、专注入口和暂停状态重启后可用，备份不复制活动计时', () async {
    await bridge.execute('selectTab', {'tab': 'focus'});
    for (final day in ['2028-02-29', '2029-03-01']) {
      await bridge.execute('planner', {
        'op': 'saveDate',
        'item': {
          'id': day,
          'title': '考试',
          'date': day,
          'pinned': true,
          'remind': true,
        },
      });
    }
    await bridge.execute('planner', {
      'op': 'start',
      'id': 'a',
      'mode': 'quick',
      'seconds': 300,
      'habitId': await create(),
    });
    await bridge.execute('planner', {'op': 'pause', 'id': 'a'});
    await AppDatabase.instance.close();
    await state.initialize();
    final snapshot = await bridge.snapshot();
    expect(snapshot['preferences']['selectedTab'], 'focus');
    final planner = snapshot['planner'];
    expect(planner['timer']['endsAt'], isNull);
    expect(planner['timer']['remaining'], inInclusiveRange(1, 300));
    expect(
      planner['dates'].where((date) => date['pinned'] == true).single['id'],
      '2029-03-01',
    );
    await bridge.execute('exportJson', {});
    final exported = jsonDecode(files.saved!);
    expect(exported['planner']['timer'], isNull);
    expect(exported['planner']['dates'], planner['dates']);
  });

  test('桥接读写真实 SQLite，快照与原生备份保持同一结构', () async {
    final id = await create();
    await bridge.execute('record', {'habitId': id});
    expect(await bridge.execute('undo', {'id': id}), isTrue);
    await bridge.execute('recordForDate', {
      'id': id,
      'day': dateKeyLocal(DateTime.now()),
      'note': '第一章',
    });
    await bridge.execute('editNote', {
      'eventId': state.events.single.id,
      'note': '第二章',
    });
    await bridge.execute('setTheme', {'themeMode': 'dark'});
    await bridge.execute('selectTab', {'tab': 'selfDiscipline'});
    await bridge.execute('markQuoteShown', {});
    final snapshot = await bridge.snapshot();
    expect(snapshot['platform'], 'native');
    expect(snapshot['format'], 'xingzhi');
    expect((snapshot['habits'] as List).single['id'], id);
    expect((snapshot['reminders'] as List).single['enabled'], false);
    expect((snapshot['events'] as List).single['note'], '第二章');
    expect(snapshot['preferences']['selectedTab'], 'selfDiscipline');
    final existing = AppState(notifications: SilentNotifications());
    await existing.initialize();
    expect(existing.events.single.note, '第二章');
    expect(existing.shouldShowQuote, false);
    existing.dispose();
  });

  test('原生恢复只提交用户选中的备份，并保留未选择恢复的偏好', () async {
    final id = await create();
    await bridge.execute('exportJson', {});
    files.selected = files.saved;
    final preview = await bridge.execute('pickBackup', {}) as Map;
    expect(preview['habits'], hasLength(1));
    await bridge.execute('deleteHabit', {'habitId': id});
    await bridge.execute('setTheme', {'themeMode': 'dark'});
    await bridge.execute('importBackup', {
      'backup': {'format': 'untrusted'},
      'restorePreferences': false,
    });
    expect(state.habits.single.name, '阅读');
    expect(state.reminders.single.habitId, state.habits.single.id);
    expect(state.preferences.themeMode.name, 'dark');
    await expectLater(bridge.execute('importBackup', {}), throwsStateError);
    files.selected = jsonEncode({'format': 'invalid'});
    await expectLater(bridge.execute('pickBackup', {}), throwsFormatException);
    await expectLater(bridge.execute('importBackup', {}), throwsStateError);
  });

  test('带今日日期的律己即时记录保留原生阈值预警', () async {
    final id = await bridge.execute('saveHabit', {
      'habit': {
        'name': '零食',
        'type': 'quota',
        'period': 'daily',
        'target': 2,
        'thresholdMode': 'fixed',
        'fixedThreshold': 1,
      },
    });
    final day = dateKeyLocal(DateTime.now());
    expect(await bridge.execute('record', {'id': id, 'day': day}), isTrue);
    expect(notifications.warnings, 1);
    await bridge.execute('record', {'id': id, 'day': day});
    expect(notifications.warnings, 1);
  });
}
