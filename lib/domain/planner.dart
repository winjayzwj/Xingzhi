part of 'backup_rules.dart';

typedef PlannerRow = Map<String, dynamic>;

const _maxDates = 10000, _maxSessions = 100000;
int _endTime(Object? value) =>
    _integer(value, 0, DateTime(2101).millisecondsSinceEpoch - 1);
void _checkRoom(int dates, int sessions) {
  if (dates > _maxDates || sessions > _maxSessions) {
    throw const FormatException('倒数日或专注记录数量已达上限');
  }
}

String _plannerId(Object? value) => _string(value, 120, nonEmpty: true);

PlannerRow _dateItem(PlannerRow row) {
  if (row['pinned'] is! bool || row['remind'] is! bool) {
    throw const FormatException('倒数日设置无效');
  }
  return {
    'id': _plannerId(row['id']),
    'title': _string(row['title'], 40, nonEmpty: true).trim(),
    'iconId': ?validIconId(row['iconId']),
    'date': _date(row['date']),
    'pinned': row['pinned'],
    'remind': row['remind'],
  };
}

PlannerRow _focusFields(PlannerRow row) {
  final mode = row['mode'];
  if (!const {'quick', 'pomodoro', 'custom', 'break'}.contains(mode)) {
    throw const FormatException('未知计时模式');
  }
  final habitId = mode == 'break' || row['habitId'] == null
      ? null
      : _id(row['habitId']);
  return {
    'id': _plannerId(row['id']),
    'mode': mode,
    'habitId': habitId,
    'goalMinutes': habitId == null
        ? 0
        : _integer(row['goalMinutes'] ?? 0, 0, 1440),
  };
}

/// A backup restores history only. Its timer must never create a new check-in.
PlannerRow readPlanner(Object? raw, {Set<int>? habitIds}) {
  final source = _object(raw ?? <String, dynamic>{});
  final dates = _rows(source['dates'] ?? [], _maxDates).map(_dateItem).toList();
  if (dates.where((d) => d['pinned']).length > 1 ||
      dates.map((d) => d['id']).toSet().length != dates.length) {
    throw const FormatException('倒数日重复或置顶过多');
  }
  final seen = <String>{};
  final sessions = <PlannerRow>[];
  for (final row in _rows(source['sessions'] ?? [], _maxSessions)) {
    final fields = _focusFields(row);
    final id = fields['habitId'];
    if (!seen.add(fields['id']) ||
        row['recorded'] is! bool ||
        id != null && habitIds != null && !habitIds.contains(id)) {
      throw const FormatException('专注记录无效');
    }
    sessions.add({
      ...fields,
      'seconds': _integer(row['seconds'], 1, 86400),
      'endedAt': _timestamp(row['endedAt']),
      'localDate': _date(row['localDate']),
      'recorded': row['recorded'],
    });
  }
  PlannerRow? timer;
  if (habitIds == null && source['timer'] != null) {
    _checkRoom(dates.length, sessions.length + 1);
    final row = _object(source['timer']);
    final duration = _integer(row['duration'], 1, 86400);
    if (seen.contains(row['id'])) throw const FormatException('重复的专注计时');
    timer = {..._focusFields(row), 'duration': duration, 'endsAt': null};
    if (row['endsAt'] != null) {
      timer['endsAt'] = _endTime(row['endsAt']);
    } else {
      final left = _integer(row['remainingMs'], 1, duration * 1000);
      timer.addAll({'remainingMs': left, 'remaining': (left + 999) ~/ 1000});
    }
  }
  return {'dates': dates, 'sessions': sessions, 'timer': timer};
}

/// Dates and focus history are appended with fresh identities on collision.
void mergePlanner(PlannerRow local, PlannerRow incoming, Map<int, int> ids) {
  _checkRoom(
    local['dates'].length + (incoming['dates']?.length ?? 0),
    local['sessions'].length +
        (incoming['sessions']?.length ?? 0) +
        (local['timer'] == null ? 0 : 1),
  );
  for (final key in ['dates', 'sessions']) {
    final target = local[key] as List;
    final used = {
      for (final row in target) row['id'],
      if (key == 'sessions') local['timer']?['id'],
    };
    var index = 0;
    final pinned = key == 'dates' && target.any((d) => d['pinned'] == true);
    for (final row in incoming[key] ?? []) {
      var id = row['id'];
      while (!used.add(id)) {
        id = 'import-${++index}';
      }
      target.add(<String, dynamic>{
        ...row,
        'id': id,
        if (pinned) 'pinned': false,
        if (key == 'sessions') 'habitId': ids[row['habitId']],
      });
    }
  }
}

void unlinkPlanner(PlannerRow planner, int id) {
  for (final item in [
    if (planner['timer'] != null) planner['timer'],
    ...planner['sessions'],
  ]) {
    if (item['habitId'] == id) {
      item['habitId'] = null;
      item['goalMinutes'] = 0;
    }
  }
}

PlannerRow? _complete(PlannerRow planner, PlannerRow timer, int endedAt) {
  final sessions = planner['sessions'] as List;
  final day = dateKeyLocal(DateTime.fromMillisecondsSinceEpoch(endedAt));
  final id = timer['habitId'];
  var seconds = timer['duration'] as int;
  if (id != null && timer['goalMinutes'] > 0) {
    for (final row in sessions.reversed) {
      if (row['habitId'] != id || row['localDate'] != day) continue;
      if (row['recorded']) break;
      seconds += row['seconds'] as int;
    }
  }
  sessions.add(<String, dynamic>{
    ..._focusFields(timer),
    'seconds': timer['duration'],
    'endedAt': endedAt,
    'localDate': day,
    'recorded': false,
  });
  planner['timer'] = null;
  if (id == null || seconds < timer['goalMinutes'] * 60) return null;
  return {'id': id, 'date': day, 'occurredAtEpochMillis': endedAt};
}

/// The caller owns this decoded copy and commits it together with any check-in.
PlannerRow? applyPlanner(PlannerRow planner, PlannerRow request, int now) {
  final op = request['op'];
  final dates = planner['dates'] as List;
  if (op == 'saveDate') {
    final raw = _object(request['item']);
    final item = _dateItem(raw);
    final index = dates.indexWhere((d) => d['id'] == item['id']);
    if (index < 0) _checkRoom(dates.length + 1, 0);
    if (item['pinned']) {
      for (final date in dates) {
        date['pinned'] = false;
      }
    }
    if (index < 0) {
      dates.add(item);
    } else {
      // Older editors omit iconId. Only an explicit null resets to automatic.
      if (!raw.containsKey('iconId') && dates[index]['iconId'] != null) {
        item['iconId'] = dates[index]['iconId'];
      }
      dates[index] = item;
    }
    return null;
  }
  final id = _plannerId(request['id']);
  if (op == 'deleteDate') {
    dates.removeWhere((date) => date['id'] == id);
    return null;
  }
  final timer = planner['timer'] as PlannerRow?;
  if (op == 'start') {
    if (timer?['id'] == id ||
        (planner['sessions'] as List).any((s) => s['id'] == id)) {
      return null;
    }
    if (timer != null) throw StateError('请先结束当前计时');
    _checkRoom(dates.length, planner['sessions'].length + 1);
    final duration = _integer(request['seconds'], 1, 86400);
    planner['timer'] = <String, dynamic>{
      ..._focusFields(request),
      'duration': duration,
      'endsAt': _endTime(now + duration * 1000),
    };
    return null;
  }
  if (!const {'settle', 'pause', 'resume', 'extend', 'cancel'}.contains(op)) {
    throw const FormatException('不支持的计时操作');
  }
  if (timer == null || timer['id'] != id) return null;
  final end = timer['endsAt'] as int?;
  if (end != null && end <= now) return _complete(planner, timer, end);
  final duration = timer['duration'] as int;
  switch (op) {
    case 'pause' when end != null:
      final left = (end - now).clamp(1, duration * 1000);
      timer.addAll({
        'endsAt': null,
        'remainingMs': left,
        'remaining': (left + 999) ~/ 1000,
      });
    case 'resume' when end == null:
      timer['endsAt'] = _endTime(now + (timer['remainingMs'] as int));
      timer.remove('remainingMs');
      timer.remove('remaining');
    case 'extend':
      if (duration + 300 > 86400) throw StateError('单轮最长为 24 小时');
      if (end != null) timer['endsAt'] = _endTime(end + 300000);
      timer['duration'] = duration + 300;
      if (end == null) {
        timer['remainingMs'] += 300000;
        timer['remaining'] += 300;
      }
    case 'cancel':
      planner['timer'] = null;
  }
  return null;
}
