import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:xingzhi/domain/backup_rules.dart';
import 'package:xingzhi/domain/cycle.dart';
import 'package:xingzhi/domain/habit_rules.dart';
import 'package:xingzhi/domain/habit_templates.dart';
import 'package:xingzhi/domain/models.dart';
import 'package:xingzhi/domain/review_rules.dart';
import 'package:xingzhi/domain/stats_rules.dart';

// The UI passes each snapshot once. Reuse the Dart models across date windows.
List<Habit> _habits = [];
List<HabitEvent> _events = [];
StatsIndex? _statsIndex;
final _byId = <int, Habit>{};

typedef Row = Map<String, dynamic>;

Habit _habit(Row row) => Habit(
  id: row['id'],
  name: row['name'],
  type: HabitType.values.byName(row['type']),
  period: PeriodType.values.byName(row['period']),
  target: row['target'],
  colorToken: row['colorToken'] ?? 'blue',
  thresholdMode: ThresholdMode.values.byName(row['thresholdMode'] ?? 'auto'),
  fixedThreshold: row['fixedThreshold'],
  lastWarnedCycleKey: row['lastWarnedCycleKey'],
  weekdays: List<int>.from(row['weekdays']),
  archivedAt: row['archivedAt'],
  pausedPeriods: [
    for (final pause in row['pausedPeriods'] ?? const [])
      HabitPause(pause['start'] as String, pause['end'] as String?),
  ],
  sortOrder: row['sortOrder'] ?? 0,
  createdAt: row['createdAt'],
  updatedAt: row['updatedAt'],
);

HabitEvent _event(Row row) => HabitEvent(
  id: row['id'],
  habitId: row['habitId'],
  occurredAtEpochMillis: row['occurredAtEpochMillis'],
  localDate: row['localDate'],
  cycleKey: row['cycleKey'],
  note: row['note'] ?? '',
);

Object? _dispatch(String action, Row input) {
  switch (action) {
    case 'planner':
      final planner = readPlanner(input['planner']);
      Row? record;
      switch (input['op']) {
        case 'merge':
          final ids = (input['ids'] as Row).map(
            (k, v) => MapEntry(int.parse(k), v as int),
          );
          mergePlanner(
            planner,
            readPlanner(input['incoming'], habitIds: ids.keys.toSet()),
            ids,
          );
        case 'unlink':
          unlinkPlanner(planner, input['habitId']);
        default:
          record = applyPlanner(planner, input, input['now']);
      }
      return {'planner': planner, 'record': ?record};
    case 'snapshot':
      final habits = (input['habits'] as List).cast<Row>().map(_habit).toList();
      _events = (input['events'] as List).cast<Row>().map(_event).toList();
      _habits = habits;
      _statsIndex = null;
      _byId
        ..clear()
        ..addEntries(_habits.map((habit) => MapEntry(habit.id!, habit)));
      return null;
    case 'validateHabit':
      validateHabit(_habit(input));
      return null;
    case 'archive':
      final habit = changeArchiveStatus(
        _habit(input['habit']),
        input['archived'],
        DateTime.fromMillisecondsSinceEpoch(input['now']),
      );
      return {
        'archivedAt': habit.archivedAt,
        'updatedAt': habit.updatedAt,
        'pausedPeriods': [
          for (final pause in habit.pausedPeriods) pause.toJson(),
        ],
      };
    case 'validateRecord':
      final habit = _byId[input['id']]!;
      final day = DateTime.parse(input['date']);
      final today = DateTime.parse(input['today']);
      validateRecordDay(habit, day, today);
      final state = currentStateFor(habit, _events, day);
      return {
        'allowed': allowsRecord(state),
        'cycleKey': state.cycleKey,
        'warn':
            state.cycleKey == cycleKeyFor(habit.period, today) &&
            shouldWarnOnRecord(
              habit: habit,
              events: _events,
              cycleKey: state.cycleKey,
            ),
      };
    case 'cycleKey':
      return cycleKeyFor(
        PeriodType.values.byName(input['period']),
        DateTime.parse(input['date']),
      );
    case 'validateBackup':
      return backupData(decodeBackup(input['text']));
    case 'csv':
      return exportEventsCsv(_habits, _events);
    case 'templates':
      return [
        for (final template in habitTemplates)
          {
            'id': template.id,
            'name': template.name,
            'description': template.description,
            'type': template.type.name,
            'period': template.period.name,
            'target': template.target,
            'weekdays': template.weekdays,
          },
      ];
    case 'weeklyReview':
      final review = weeklyGoalReview(
        habits: _habits,
        events: _events,
        localNow: DateTime.parse(input['today']),
      );
      return {
        'currentStart': dateKeyLocal(review.currentStart),
        'currentEnd': dateKeyLocal(review.currentEnd),
        'previousStart': dateKeyLocal(review.previousStart),
        'previousEnd': dateKeyLocal(review.previousEnd),
        'eligibleHabitCount': review.eligibleHabitCount,
        'scheduledCount': review.scheduledCount,
        'completedCount': review.completedCount,
        'previousCompletedCount': review.previousCompletedCount,
        'completedDelta': review.completedDelta,
        'hasEndedDays': review.hasEndedDays,
        'hasComparison': review.hasComparison,
        'currentRatePercent': review.currentRatePercent,
        'previousRatePercent': review.previousRatePercent,
      };
    case 'stats':
      final start = DateTime.parse(input['start']);
      final end = DateTime.parse(input['end']);
      final today = DateTime.parse(input['today']);
      if (_statsIndex?.today != today) {
        _statsIndex = StatsIndex(
          habits: _habits,
          events: _events,
          localNow: today,
        );
      }
      final index = _statsIndex!;
      final stats = index.window(startDate: start, endDate: end);
      return {
        'goalEndedCycles': stats.goalEndedCycles,
        'goalMetCycles': stats.goalMetCycles,
        'quotaEndedCycles': stats.quotaEndedCycles,
        'quotaHeldCycles': stats.quotaHeldCycles,
        'goalRatePercent': stats.goalRatePercent,
        'quotaRatePercent': stats.quotaRatePercent,
        'totalRecords': stats.totalRecords,
        'oneTimeGoalCompletedCount': stats.oneTimeGoalCompletedCount,
        'trend': index.trend(startDate: start, endDate: end),
        'currentGoalStreak': index.currentGoalStreak,
        'summaries': [
          for (final item in stats.summaries)
            {
              'habitId': item.habit.id,
              'endedCycleCount': item.endedCycleCount,
              'metCycleCount': item.metCycleCount,
              'recordCount': item.recordCount,
              'oneTimeCompletedCount': item.oneTimeCompletedCount,
              'streak': {
                'current': item.streak.current,
                'longest': item.streak.longest,
              },
            },
        ],
      };
    default:
      throw StateError('未知领域操作');
  }
}

void main() {
  globalContext['xingzhiDomain'] = ((JSString action, JSString input) {
    try {
      final result = _dispatch(action.toDart, jsonDecode(input.toDart) as Row);
      return jsonEncode({'value': result}).toJS;
    } catch (error) {
      final message = switch (error) {
        FormatException() => error.message,
        ArgumentError() => error.message.toString(),
        StateError() => error.message,
        _ => error.toString(),
      };
      return jsonEncode({'error': message}).toJS;
    }
  }).toJS;
}
