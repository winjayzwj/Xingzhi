import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/app_state.dart';
import '../domain/backup_rules.dart';
import '../domain/cycle.dart';
import '../domain/habit_rules.dart';
import '../domain/icon_catalog.dart';
import '../domain/models.dart';
import 'common.dart';
import 'icon_picker.dart';
import 'lunar_dates.dart';
import 'lunar_picker.dart';

String _id() =>
    '${DateTime.now().microsecondsSinceEpoch}-${math.Random.secure().nextInt(1 << 30)}';

String _message(Object error) => switch (error) {
  FormatException(:final message) || StateError(:final message) => message,
  ArgumentError(:final message) => message.toString(),
  _ => '操作未完成，请稍后重试',
};

Iterable<PlannerRow> _sessions(AppState state) =>
    (state.planner['sessions'] as List).cast<PlannerRow>();

int _suggest(Habit h) {
  final match = RegExp(r'(\d+)\s*分钟').firstMatch(h.name);
  return math.min(1440, int.tryParse(match?[1] ?? '') ?? 0);
}

int _previousGoal(AppState state, Habit h) {
  for (final row in (state.planner['sessions'] as List).reversed) {
    if (row['habitId'] == h.id) return row['goalMinutes'];
  }
  return _suggest(h);
}

PlannerRow _start(String mode, int seconds, Habit? habit, int goal) => {
  'op': 'start',
  'id': _id(),
  'mode': mode,
  'seconds': seconds,
  'habitId': habit?.id,
  'goalMinutes': habit == null ? 0 : goal,
};

Future<void> quickFocus(
  BuildContext context,
  AppState state, {
  Habit? habit,
  bool pomodoro = false,
}) async {
  try {
    if (state.planner['timer'] == null) {
      await state.updatePlanner(
        _start(
          pomodoro ? 'pomodoro' : 'quick',
          pomodoro ? 1500 : 300,
          habit,
          habit == null ? 0 : _previousGoal(state, habit),
        ),
      );
    }
    if (context.mounted && state.planner['timer'] != null) {
      await switchTab(context, state, AppTab.focus);
    }
  } catch (error) {
    if (context.mounted) notice(context, _message(error));
  }
}

String _two(int n) => n.toString().padLeft(2, '0');

class FocusPage extends StatefulWidget {
  const FocusPage({super.key, required this.state});
  final AppState state;

  @override
  State<FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends State<FocusPage> {
  static const modes = {'quick': '先做 5 分钟', 'pomodoro': '番茄钟', 'custom': '自定义'};
  AppState get state => widget.state;
  String choice = 'quick';
  int custom = 15;
  int? linked;
  int goal = 0;
  bool cumulative = false;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    final timer = state.planner['timer'];
    if (timer != null) {
      choice = timer['mode'] == 'break' ? 'pomodoro' : timer['mode'];
      if (choice == 'custom') custom = (timer['duration'] + 59) ~/ 60;
      linked = timer['habitId'];
      goal = timer['goalMinutes'];
      cumulative = goal != 0;
    }
  }

  Future<void> send(PlannerRow request) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await state.updatePlanner(request);
    } catch (error) {
      if (mounted) notice(context, _message(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> command(String op, PlannerRow timer) async {
    if (op == 'cancel' &&
        !await confirm(
          context,
          '提前结束？',
          timer['mode'] == 'break' ? '将结束本次休息。' : '这轮不计入专注，也不会打卡。',
          action: '结束计时',
        )) {
      return;
    }
    if (mounted) await send({'op': op, 'id': timer['id']});
  }

  Future<void> permission() async {
    final result = await state.requestNotificationPermission();
    if (mounted) {
      notice(context, switch (result) {
        PermissionCapability.unavailable => '请在系统设置中允许通知',
        PermissionCapability.degraded => '已开启提醒，通知可能延迟',
        PermissionCapability.available => '已开启提醒',
      });
    }
  }

  Widget minutes(
    String label,
    int value,
    ValueChanged<int> change, {
    Key? key,
  }) => TextFormField(
    key: key,
    initialValue: '$value',
    keyboardType: TextInputType.number,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(4),
    ],
    decoration: InputDecoration(
      labelText: label,
      suffixText: '分钟',
      errorText: value < 1 || value > 1440 ? '请输入 1 至 1440 分钟' : null,
    ),
    onChanged: (text) => setState(() => change(int.tryParse(text) ?? 0)),
  );

  @override
  Widget build(BuildContext context) {
    final styles = Theme.of(context).textTheme;
    final now = DateTime.now(), today = dateKeyLocal(now);
    final timer = state.planner['timer'] as PlannerRow?;
    final mode = timer?['mode'] ?? choice;
    final seconds = mode == 'custom'
        ? custom * 60
        : mode == 'pomodoro'
        ? 1500
        : 300;
    final validDuration = seconds > 0 && seconds <= 86400;
    final habits = {for (final h in state.habits) h.id: h};
    final eligible = <Habit>[];
    if (timer == null) {
      final counts = <int, int>{};
      final keys = <int?, String>{
        for (final h in state.activeHabits)
          if (h.type == HabitType.goal && isHabitScheduledOn(h, now))
            h.id: cycleKeyFor(h.period, now),
      };
      for (final event in state.events) {
        if (keys[event.habitId] == event.cycleKey) {
          counts[event.habitId] = (counts[event.habitId] ?? 0) + 1;
        }
      }
      for (final id in keys.keys) {
        final h = habits[id]!;
        if ((counts[id] ?? 0) < h.target) eligible.add(h);
      }
    }
    final h = timer == null
        ? eligible.where((h) => h.id == linked).firstOrNull
        : habits[timer['habitId']];
    final target =
        timer?['goalMinutes'] ?? (h != null && cumulative ? goal : 0);
    final deadline = timer?['endsAt'] as int?;
    final end = deadline == null
        ? now.add(
            Duration(milliseconds: timer?['remainingMs'] ?? seconds * 1000),
          )
        : DateTime.fromMillisecondsSinceEpoch(deadline);
    final endDay = dateKeyLocal(end);
    final rounds = <PlannerRow>[];
    PlannerRow? last;
    int total = 0, accumulated = 0;
    // Restored sessions are appended. Keep settlement order for credit, but
    // use completion time for the recent list and the post-pomodoro break.
    for (final row in _sessions(state)) {
      if (h != null && row['habitId'] == h.id && row['localDate'] == endDay) {
        accumulated = row['recorded']
            ? 0
            : accumulated + (row['seconds'] as int);
      }
      if (row['localDate'] != today) continue;
      if (last == null || row['endedAt'] >= last['endedAt']) last = row;
      if (row['mode'] == 'break') continue;
      rounds.add(row);
      total += row['seconds'] as int;
    }
    rounds.sort((a, b) => (b['endedAt'] as int).compareTo(a['endedAt']));

    String checkInHint() {
      if (h == null) return '只记录专注时长。';
      if (h.isArchived) return '习惯已归档，本轮只记录专注时长。';
      if (h.type != HabitType.goal) return '习惯已改为克制，本轮只记录专注时长。';
      if (!isHabitScheduledOn(h, end)) return '结束当天没有安排，本轮只记录专注时长。';
      if ((timer != null || endDay != today) &&
          currentStateFor(h, state.events, end).completed) {
        return '目标已完成，本轮只记录专注时长。';
      }
      final day = endDay == today ? '今天' : '${end.month}月${end.day}日';
      if (target > 0) {
        return '$day已累计 ${accumulated ~/ 60} 分钟，满 $target 分钟自动打卡。';
      }
      if (cumulative) return '请设置每日目标。';
      return endDay == today ? '完成一轮后自动打卡一次。' : '完成后自动打卡，记入 $day。';
    }

    final canStart =
        !busy &&
        validDuration &&
        (h == null || !cumulative || goal > 0 && goal <= 1440);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 108),
      children: [
        Row(
          spacing: 12,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text('专注', style: styles.headlineMedium),
                  Text('今天 · ${total ~/ 60} 分钟', style: styles.bodyMedium),
                ],
              ),
            ),
            actionArt(
              mode == 'pomodoro'
                  ? 'pomodoro'
                  : mode == 'break'
                  ? 'leaf'
                  : 'quick',
              size: 48,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Panel(
          child: Column(
            spacing: 12,
            children: [
              if (timer == null)
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  children: [
                    for (final m in modes.entries)
                      ChoiceChip(
                        label: Text(m.key == 'quick' ? '5 分钟' : m.value),
                        selected: choice == m.key,
                        showCheckmark: false,
                        onSelected: busy
                            ? null
                            : (_) => setState(() => choice = m.key),
                      ),
                  ],
                )
              else
                Text(
                  mode == 'break' ? '休息' : h?.name ?? modes[mode]!,
                  style: styles.titleMedium,
                  textAlign: TextAlign.center,
                ),
              _Dial(timer: timer, seconds: validDuration ? seconds : 0),
              if (timer == null && mode == 'custom')
                minutes('专注时长', custom, (n) => custom = n),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  if (timer == null) ...[
                    FilledButton.icon(
                      icon: const Icon(Icons.play_arrow_rounded),
                      onPressed: canStart
                          ? () => send(_start(choice, seconds, h, target))
                          : null,
                      label: const Text('开始专注'),
                    ),
                    if (last?['mode'] == 'pomodoro')
                      OutlinedButton(
                        onPressed: busy
                            ? null
                            : () => send(_start('break', 300, null, 0)),
                        child: const Text('休息 5 分钟'),
                      ),
                  ] else ...[
                    TextButton(
                      onPressed: busy ? null : () => command('cancel', timer),
                      child: const Text('结束'),
                    ),
                    FilledButton(
                      onPressed: busy
                          ? null
                          : () => command(
                              timer['endsAt'] == null ? 'resume' : 'pause',
                              timer,
                            ),
                      child: Text(timer['endsAt'] == null ? '继续' : '暂停'),
                    ),
                    TextButton(
                      onPressed: busy || timer['duration'] > 86100
                          ? null
                          : () => command('extend', timer),
                      child: const Text('+5 分钟'),
                    ),
                  ],
                ],
              ),
              if (mode == 'pomodoro' && timer == null)
                Text('专注 25 分钟后，可休息 5 分钟', style: styles.bodySmall),
            ],
          ),
        ),
        if (mode != 'break') ...[
          const SizedBox(height: 14),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Text('关联习惯', style: styles.titleMedium),
                if (timer != null)
                  Text(h?.name ?? '仅计时')
                else
                  DropdownButton<int>(
                    isExpanded: true,
                    value: h?.id ?? -1,
                    items: [
                      const DropdownMenuItem(value: -1, child: Text('仅计时')),
                      for (final item in eligible)
                        DropdownMenuItem(
                          value: item.id,
                          child: Text(
                            item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: busy
                        ? null
                        : (id) => setState(() {
                            linked = id;
                            final next = habits[id];
                            goal = next == null
                                ? 0
                                : _previousGoal(state, next);
                            cumulative = goal > 0;
                          }),
                  ),
                if (h != null && timer == null) ...[
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('累计时长打卡'),
                    value: cumulative,
                    onChanged: (value) => setState(() {
                      cumulative = value;
                      if (value && goal == 0) {
                        goal = _suggest(h) == 0 ? 20 : _suggest(h);
                      }
                    }),
                  ),
                  if (cumulative)
                    minutes(
                      '每日累计目标',
                      goal,
                      (n) => goal = n,
                      key: ValueKey(h.id),
                    ),
                ],
                Text(checkInHint(), style: styles.bodySmall),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Text('今日专注 · ${rounds.length} 轮', style: styles.titleMedium),
              if (rounds.isEmpty) Text('完成的专注会记在这里。', style: styles.bodySmall),
              for (final row in rounds.take(4))
                Builder(
                  builder: (_) {
                    final time = DateTime.fromMillisecondsSinceEpoch(
                      row['endedAt'],
                    );
                    return Wrap(
                      spacing: 12,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Text('${_two(time.hour)}:${_two(time.minute)}'),
                        Text(
                          '${habits[row['habitId']]?.name ?? '专注'}${row['recorded'] ? ' · 本轮达标' : ''}',
                        ),
                        Text('${row['seconds'] ~/ 60} 分钟'),
                      ],
                    );
                  },
                ),
              if (state.notificationCapability ==
                  PermissionCapability.unavailable)
                TextButton.icon(
                  onPressed: permission,
                  icon: const Icon(Icons.notifications_none_rounded),
                  label: const Text('开启结束提醒'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// Only the dial ticks. The app owns session settlement and persistence.
class _Dial extends StatefulWidget {
  const _Dial({required this.timer, required this.seconds});
  final PlannerRow? timer;
  final int seconds;
  @override
  State<_Dial> createState() => _DialState();
}

class _DialState extends State<_Dial> {
  Timer? tick;
  @override
  void initState() {
    super.initState();
    restart();
  }

  @override
  void didUpdateWidget(_Dial oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.timer?['endsAt'] != widget.timer?['endsAt']) restart();
  }

  void restart() {
    tick?.cancel();
    if (widget.timer?['endsAt'] != null) {
      tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
    }
  }

  @override
  void dispose() {
    tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final timer = widget.timer;
    final end = timer?['endsAt'] as int?;
    final duration = timer?['duration'] as int? ?? widget.seconds;
    final left = end == null
        ? ((timer?['remaining'] as int?) ?? duration)
        : ((end - DateTime.now().millisecondsSinceEpoch + 999) ~/ 1000).clamp(
            0,
            duration,
          );
    final rest = timer?['mode'] == 'break';
    final color = Theme.of(context).colorScheme.primary;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: math.min(250, MediaQuery.sizeOf(context).height * .33),
      ),
      child: AspectRatio(
        aspectRatio: 1,
        child: CustomPaint(
          painter: _Ticks(color, duration == 0 ? 0 : left / duration),
          child: FractionallySizedBox(
            widthFactor: .73,
            heightFactor: .68,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  actionArt(rest ? 'breathing' : 'panda', size: 32),
                  Text(
                    '${_two(left ~/ 60)}:${_two(left % 60)}',
                    style: TextStyle(
                      fontSize: 54,
                      fontWeight: FontWeight.w400,
                      fontFeatures: [FontFeature.tabularFigures()],
                      letterSpacing: -1.8,
                      color: color,
                    ),
                  ),
                  Text(
                    timer == null
                        ? '准备开始'
                        : end == null
                        ? '已暂停'
                        : rest
                        ? '休息中'
                        : '专注中',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Ticks extends CustomPainter {
  const _Ticks(this.color, this.progress);
  final Color color;
  final double progress;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.width / 260);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    final faint = color.withValues(alpha: .14);
    const radius = 122.0;
    canvas.drawCircle(Offset.zero, radius, pen..color = faint);
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      pen..color = color,
    );
    for (int i = 0; i < 60; i++) {
      final major = i % 5 == 0;
      pen.color = i >= 60 * progress
          ? faint
          : major
          ? color
          : color.withValues(alpha: .52);
      canvas.drawLine(
        const Offset(0, -113),
        Offset(0, major ? -102 : -108),
        pen,
      );
      canvas.rotate(math.pi / 30);
    }
    canvas.rotate(2 * math.pi * progress);
    canvas.drawCircle(const Offset(0, -radius), 4, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Ticks old) =>
      old.color != color || old.progress != progress;
}

// Compare calendar dates, so a daylight saving transition never drops a day.
int _days(String key, DateTime now) {
  final d = DateTime.parse(key);
  return DateTime.utc(
    d.year,
    d.month,
    d.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
}

class DatePanel extends StatefulWidget {
  const DatePanel({super.key, required this.state});
  final AppState state;
  @override
  State<DatePanel> createState() => _DatePanelState();
}

class _DatePanelState extends State<DatePanel> {
  bool expanded = false;
  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final today = DateTime.now();
    final dates =
        [
          for (final row in (state.planner['dates'] as List).cast<PlannerRow>())
            (item: row, days: _days(row['date'], today)),
        ]..sort((a, b) {
          if (a.item['pinned'] != b.item['pinned']) {
            return a.item['pinned'] ? -1 : 1;
          }
          if (a.days.isNegative != b.days.isNegative) {
            return a.days.isNegative ? 1 : -1;
          }
          return a.days.abs().compareTo(b.days.abs());
        });
    final styles = Theme.of(context).textTheme;
    Widget tile(int i) {
      final (:item, :days) = dates[i];
      final lunar = lunarDay(DateTime.parse(item['date']));
      return InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => editDate(context, state, item: item),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            spacing: 10,
            children: [
              actionArt(
                validIconId(item['iconId']) ?? iconForDate(item['title']),
                size: 36,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 8,
                      children: [
                        Text(item['title'], style: styles.titleMedium),
                        Text(
                          days == 0
                              ? '就在今天'
                              : days > 0
                              ? '还有 $days 天'
                              : '已过 ${-days} 天',
                        ),
                      ],
                    ),
                    Text(
                      [
                        if (item['pinned']) '置顶',
                        item['date'],
                        if (lunar.full.isNotEmpty) '农历 ${lunar.full}',
                        if (item['remind']) '提醒',
                      ].join(' · '),
                      style: styles.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 6, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('倒数日', style: styles.titleMedium)),
              IconButton(
                onPressed: () => editDate(context, state),
                tooltip: '添加倒数日',
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          if (dates.isEmpty)
            TextButton.icon(
              icon: actionArt('date', size: 26),
              onPressed: () => editDate(context, state),
              label: const Text('添加一个重要日子'),
            )
          else if (expanded && dates.length > 3)
            SizedBox(
              height: MediaQuery.sizeOf(context).height * .5,
              child: ListView.builder(
                primary: false,
                itemCount: dates.length,
                itemBuilder: (_, i) => tile(i),
              ),
            )
          else
            for (int i = 0; i < math.min(3, dates.length); i++) tile(i),
          if (dates.length > 3)
            TextButton(
              onPressed: () => setState(() => expanded = !expanded),
              child: Text(expanded ? '收起' : '查看全部 ${dates.length} 个'),
            ),
        ],
      ),
    );
  }
}

Future<void> editDate(
  BuildContext context,
  AppState state, {
  PlannerRow? item,
}) async {
  var title = item?['title'] as String? ?? '';
  var iconId = validIconId(item?['iconId']);
  var date = item == null
      ? dateOnly(DateTime.now())
      : DateTime.parse(item['date']);
  bool pinned = item?['pinned'] ?? state.planner['dates'].isEmpty;
  bool remind = item?['remind'] ?? false;
  final id = item?['id'] ?? _id();
  bool busy = false;
  String? error;
  final result = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheet) => StatefulBuilder(
      builder: (sheet, update) {
        Future<void> save({bool remove = false}) async {
          if (busy) return;
          if (remove &&
              !await confirm(sheet, '删除倒数日？', item!['title'], action: '删除')) {
            return;
          }
          if (!sheet.mounted) return;
          update(() => busy = true);
          try {
            await state.updatePlanner(
              remove
                  ? {'op': 'deleteDate', 'id': id}
                  : {
                      'op': 'saveDate',
                      'item': {
                        'id': id,
                        'title': title.trim(),
                        'iconId': iconId,
                        'date': dateKeyLocal(date),
                        'remind': remind,
                        'pinned': pinned,
                      },
                    },
            );
            if (sheet.mounted && ModalRoute.of(sheet)?.isCurrent == true) {
              Navigator.pop(sheet, remove ? '倒数日已删除' : '倒数日已保存');
            }
          } catch (e) {
            if (sheet.mounted) {
              update(() {
                busy = false;
                error = _message(e);
              });
            }
          }
        }

        final capability = state.notificationCapability;
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20,
              24,
              20,
              16 + MediaQuery.viewInsetsOf(sheet).bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                Text(
                  item == null ? '添加倒数日' : '编辑倒数日',
                  style: Theme.of(sheet).textTheme.titleLarge,
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    IconPickerButton(
                      selected: iconId,
                      automatic: iconForDate(title),
                      onChanged: busy
                          ? null
                          : (id) => update(() => iconId = id),
                    ),
                    Expanded(
                      child: TextFormField(
                        initialValue: title,
                        maxLength: 40,
                        enabled: !busy,
                        decoration: const InputDecoration(
                          labelText: '倒数日名称',
                          hintText: '例如，考试',
                        ),
                        onChanged: (v) => update(() => title = v),
                      ),
                    ),
                  ],
                ),
                OutlinedButton.icon(
                  onPressed: busy
                      ? null
                      : () async {
                          final next = await showLunarDatePicker(
                            context: sheet,
                            initialDate: date,
                            firstDate: DateTime(1900),
                            lastDate: DateTime(2100, 12, 31),
                            helpText: '重要日期',
                            cancelText: '取消',
                            confirmText: '确定',
                          );
                          if (next != null && sheet.mounted) {
                            update(() => date = next);
                          }
                        },
                  icon: const Icon(Icons.event_outlined),
                  label: Text(dateKeyLocal(date)),
                ),
                Text(
                  '农历 ${lunarDay(date).full}',
                  textAlign: TextAlign.center,
                  style: Theme.of(sheet).textTheme.bodySmall,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('置顶到今日'),
                  value: pinned,
                  onChanged: busy ? null : (v) => update(() => pinned = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('当天 09:00 提醒'),
                  value: remind,
                  subtitle: !remind
                      ? null
                      : Text(
                          !DateTime(
                                date.year,
                                date.month,
                                date.day,
                                9,
                              ).isAfter(DateTime.now())
                              ? '提醒时间已过'
                              : switch (capability) {
                                  PermissionCapability.unavailable =>
                                    '请在系统设置中允许通知',
                                  PermissionCapability.degraded => '通知可能延迟',
                                  PermissionCapability.available => '使用设备当地时间',
                                },
                        ),
                  onChanged: busy
                      ? null
                      : (v) async {
                          update(() => remind = v);
                          if (v &&
                              capability == PermissionCapability.unavailable) {
                            await state.requestNotificationPermission();
                            if (sheet.mounted) update(() {});
                          }
                        },
                ),
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(color: Theme.of(sheet).colorScheme.error),
                  ),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 6,
                  children: [
                    if (item != null)
                      TextButton(
                        onPressed: busy ? null : () => save(remove: true),
                        child: Text(
                          '删除',
                          style: TextStyle(
                            color: Theme.of(sheet).colorScheme.error,
                          ),
                        ),
                      ),
                    TextButton(
                      onPressed: busy ? null : () => Navigator.pop(sheet),
                      child: const Text('取消'),
                    ),
                    FilledButton(
                      onPressed:
                          busy ||
                              title.trim().isEmpty ||
                              title.trim().length > 40
                          ? null
                          : () => save(),
                      child: const Text('保存'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  if (result != null && context.mounted) notice(context, result);
}
