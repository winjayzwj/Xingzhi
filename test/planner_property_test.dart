import 'package:flutter_test/flutter_test.dart';
import 'package:xingzhi/domain/backup_rules.dart';

void main() {
  final start = DateTime(2026, 11, 2, 9).millisecondsSinceEpoch;
  late Map<String, dynamic> state;
  setUp(() => state = readPlanner(null));

  // Reopen after each transition. Only simulate a successful write when expected.
  Map<String, dynamic>? command(
    String op,
    String id,
    int now, {
    String mode = 'quick',
    int habit = 1,
    int seconds = 300,
  }) {
    final result = applyPlanner(state, {
      'op': op,
      'id': id,
      'seconds': seconds,
      'mode': mode,
      'habitId': habit,
      'goalMinutes': 20,
    }, now);
    state = readPlanner(state);
    return result;
  }

  test('暂停精确到毫秒，暂停和运行中加时均不损失已用时长', () {
    for (final elapsed in [0, 1, 499, 999, 1000, 90001, 299999]) {
      final id = 'p$elapsed', paused = start + elapsed;
      command('start', id, start);
      command('pause', id, paused);
      expect(state['timer']['remainingMs'], 300000 - elapsed);
      command('settle', id, start + 86400000);
      expect(state['sessions'], isEmpty);
      command('extend', id, start + 86400000);
      final resumed = paused + 90000000;
      command('resume', id, resumed);
      expect(state['timer']['endsAt'], start + 90600000);
      command('extend', id, resumed);
      expect(state['timer']['endsAt'], start + 90900000);
      command('settle', '$id-stale', start + 90899998);
      expect(state['timer'], isNotNull);
      command('cancel', id, start + 90899999);
      expect(state['timer'], isNull);
      expect(state['sessions'], isEmpty);
    }
  });

  test('24 轮五分钟每四轮达标，恰好到期先结算，重试不重复计入', () {
    const ops = ['cancel', 'settle', 'pause', 'resume', 'extend'];
    for (var i = 1; i <= 24; i++) {
      final id = 'r$i', end = start + i * 300000;
      command('start', id, end - 300000);
      final credit = command(ops[i % ops.length], id, end);
      expect(credit != null, i % 4 == 0, reason: id);
      if (credit != null) state['sessions'].last['recorded'] = true;
      for (var k = 0; k < 5; k++) {
        expect(command('settle', id, end + k), isNull);
        expect(state['sessions'], hasLength(i));
      }
      command('start', id, end + 5);
      expect(state['timer'], isNull);
    }
  });

  test('跨午夜依据截止日，累计排除昨日、休息和其他习惯', () {
    final midnight = DateTime(2026, 11, 3).millisecondsSinceEpoch;
    for (final delay in [0, 86400000]) {
      state = readPlanner(null);
      command('start', 'prev', midnight - 1200000, seconds: 900);
      command('settle', 'prev', midnight - 300000);
      command('start', 'night', midnight - 300000);
      expect(command('settle', 'night', midnight + delay), isNull);
      expect(state['sessions'].last['localDate'], '2026-11-03');
      if (delay > 0) continue;
      var time = midnight;
      for (final id in ['break', 'other', 'two', 'three', 'four']) {
        command(
          'start',
          id,
          time,
          mode: id == 'break' ? 'break' : 'quick',
          habit: id == 'other' ? 2 : 1,
        );
        time += 300000;
        expect(command('settle', id, time) != null, id == 'four', reason: id);
      }
    }
  });

  test('倒数日达上限仍可编辑，超量新增和合并不破坏可读性', () {
    Map<String, dynamic> item(int i) => {
      'id': 'd$i',
      'title': '纪念日',
      'date': '2028-02-29',
      'remind': false,
      'pinned': i == 0,
    };
    state = readPlanner({'dates': List.generate(10000, item)});
    void save(int i) =>
        applyPlanner(state, {'op': 'saveDate', 'item': item(i)}, start);
    save(9999);
    expect(() => save(10000), throwsFormatException);
    final incoming = readPlanner({
      'dates': [item(0)],
    });
    expect(() => mergePlanner(state, incoming, {}), throwsFormatException);
    expect(readPlanner(state)['dates'], hasLength(10000));
  });

  test('为正在计时的一轮预留最后一个位置，超量合并不写入任何条目', () {
    Map<String, dynamic> row(int i) => {
      'id': 's$i',
      'mode': 'quick',
      'seconds': 300,
      'recorded': false,
      'localDate': '2026-11-02',
      'endedAt': start - 100000 + i,
    };
    state['sessions'] = List.generate(99999, row);
    void begin(String id) => applyPlanner(state, {
      'op': 'start',
      'id': id,
      'mode': 'quick',
      'seconds': 300,
    }, start);
    begin('active');
    final incoming = readPlanner({
      'dates': [
        {
          'id': 'd',
          'date': '2026-11-03',
          'title': '考试',
          'pinned': true,
          'remind': true,
        },
      ],
      'sessions': [row(99999)],
    });
    expect(() => mergePlanner(state, incoming, {}), throwsFormatException);
    expect(state['dates'], isEmpty);
    expect(state['sessions'], hasLength(99999));
    command('settle', 'active', start + 300000);
    expect(state['sessions'], hasLength(100000));
    expect(() => begin('overflow'), throwsFormatException);
    expect(state['timer'], isNull);
  });

  test('超出本地日期上界的开始、加时和恢复都保留原状态', () {
    final last = DateTime(2101).millisecondsSinceEpoch - 300001;
    expect(() => command('start', 'id', last + 1), throwsFormatException);
    expect(state['timer'], isNull);
    command('start', 'id', last);
    expect(() => command('extend', 'id', last), throwsFormatException);
    expect(state['timer']['duration'], 300);
    command('pause', 'id', last);
    expect(() => command('resume', 'id', last + 1), throwsFormatException);
    expect(state['timer']['remainingMs'], 300000);
    expect(state['timer']['endsAt'], isNull);
  });
}
