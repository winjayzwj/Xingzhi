import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/app_state.dart';
import '../domain/cycle.dart';
import '../domain/models.dart';
import '../domain/review_rules.dart';
import '../domain/stats_rules.dart';
import 'common.dart';
import 'lunar_dates.dart';
import 'lunar_picker.dart';
import 'habits.dart';

String _md(DateTime d) => '${d.month}月${d.day}日';
String _rate(int? n) => n == null ? '—' : '$n%';
DateTime _shift(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

class StatsPage extends StatefulWidget {
  const StatsPage({super.key, required this.state});
  final AppState state;
  @override
  State<StatsPage> createState() => _StatsPageState();
}

// Keep only the last report in this route. Reopening a tab should not build
// another lifetime index when the snapshots and local date are unchanged.
class _Report {
  late StatsIndex index;
  late WeeklyGoalReview review;
  late OverallStats stats;
  late List<int> counts, minutes;
  int rounds = 0, recorded = 0, seconds = 0;
  Object? snapshot, window;

  void prepare(AppState state, DateTime today, DateTime start, DateTime end) {
    final source = (state.habits, state.events, today);
    if (source != snapshot) {
      index = StatsIndex.fromHistory(
        habits: state.habits,
        history: state.history,
        localNow: today,
      );
      review = weeklyGoalReview(
        habits: state.habits,
        events: state.events,
        localNow: today,
      );
      snapshot = source;
    }
    final sessions = state.planner['sessions'] as List;
    final request = (source, sessions, start, end);
    if (request == window) return;
    stats = index.window(startDate: start, endDate: end);
    counts = index.trend(startDate: start, endDate: end);
    final first = dateKeyLocal(start), last = dateKeyLocal(end);
    final daily = <String, int>{};
    rounds = recorded = seconds = 0;
    for (final s in sessions) {
      final key = s['localDate'] as String;
      if (s['mode'] == 'break' ||
          key.compareTo(first) < 0 ||
          key.compareTo(last) > 0) {
        continue;
      }
      rounds++;
      if (s['recorded'] == true) recorded++;
      final duration = s['seconds'] as int;
      seconds += duration;
      daily[key] = (daily[key] ?? 0) + duration;
    }
    minutes = List.generate(
      counts.length,
      (i) => (daily[dateKeyLocal(_shift(start, i))] ?? 0) ~/ 60,
    );
    window = request;
  }
}

class _StatsPageState extends State<StatsPage> {
  static const _key = PageStorageKey<String>('stats-filter');
  late final _Report report;
  int days = 7;
  DateTimeRange? custom;
  bool heat = false;
  DateTime? selected;

  // Keep range and chart choices when another tab temporarily replaces this one.
  @override
  void initState() {
    super.initState();
    final bucket = PageStorage.maybeOf(context);
    report =
        bucket?.readState(context, identifier: _Report) as _Report? ??
        _Report();
    bucket?.writeState(context, report, identifier: _Report);
    final saved = bucket?.readState(context, identifier: _key);
    if (saved is (int, DateTimeRange?, bool)) {
      days = saved.$1;
      custom = saved.$2;
      heat = saved.$3;
    }
  }

  void _change(VoidCallback apply) {
    setState(apply);
    PageStorage.maybeOf(context)
        ?.writeState(context, (days, custom, heat), identifier: _key);
  }

  Future<void> _pickRange(DateTime start, DateTime end) async {
    var first = windowStartFor(report.index.today, 366);
    for (final h in widget.state.habits) {
      final created = dateOnly(
        DateTime.fromMillisecondsSinceEpoch(h.createdAt),
      );
      if (created.isBefore(first)) first = created;
    }
    for (final s in widget.state.planner['sessions'] as List) {
      final day = DateTime.parse(s['localDate'] as String);
      if (day.isBefore(first)) first = day;
    }
    final result = await showDialog<DateTimeRange>(
      context: context,
      builder: (_) => LunarDatePickerDialog(
        title: '选择统计时段',
        first: first,
        last: report.index.today,
        initial: end,
        rangeStart: start.isBefore(first) ? first : start,
      ),
    );
    if (mounted && result != null) {
      _change(() {
        custom = result;
        selected = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = dateOnly(DateTime.now());
    final range = custom?.end.isAfter(today) == true ? null : custom;
    final end = range?.end ?? today;
    final start = range?.start ?? windowStartFor(today, days);
    report.prepare(widget.state, today, start, end);
    final _Report(
      :index,
      :review,
      :stats,
      :counts,
      :minutes,
      :rounds,
      :recorded,
      :seconds,
    ) = report;
    final day =
        selected != null &&
            !selected!.isBefore(start) &&
            !selected!.isAfter(end)
        ? selected!
        : end;
    final active = DateTime.utc(
      day.year,
      day.month,
      day.day,
    ).difference(DateTime.utc(start.year, start.month, start.day)).inDays;
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final events = recordsForReviewDay(widget.state.history.onDay(day), day);
    final names = {for (final h in widget.state.habits) h.id: h};

    void select(int n) => setState(() => selected = _shift(start, n));
    Widget metric(String title, String value, String caption, String art) =>
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              spacing: 6,
              children: [
                actionArt(art, size: 23),
                Flexible(child: Text(title, style: text.bodyMedium)),
              ],
            ),
            const SizedBox(height: 4),
            Text(value, style: text.headlineMedium),
            Text(
              caption,
              style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        );
    Widget chart(List<int> data, String unit) => Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            Text(
              '${_md(day)}  ·  ${data[active]} $unit',
              style: text.bodyMedium,
            ),
            Text(
              '峰值 ${data.reduce(math.max)}',
              style: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
        LayoutBuilder(
          builder: (context, box) {
            void point(Offset pos) {
              final n =
                  (data.length <= 14
                          ? (pos.dx / box.maxWidth * data.length).floor()
                          : ((pos.dx - 6) /
                                    (box.maxWidth - 12) *
                                    (data.length - 1))
                                .round())
                      .clamp(0, data.length - 1);
              if (n != active) select(n);
            }

            String describe(int i) =>
                '${dateKeyLocal(_shift(start, i))}，${data[i]} $unit';
            return Semantics(
              container: true,
              excludeSemantics: true,
              label: unit == '分钟' ? '每日专注趋势' : '每日记录趋势',
              value: describe(active),
              increasedValue: active < data.length - 1
                  ? describe(active + 1)
                  : null,
              decreasedValue: active > 0 ? describe(active - 1) : null,
              onIncrease: active < data.length - 1
                  ? () => select(active + 1)
                  : null,
              onDecrease: active > 0 ? () => select(active - 1) : null,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => point(d.localPosition),
                onHorizontalDragUpdate: (d) => point(d.localPosition),
                child: CustomPaint(
                  size: Size(box.maxWidth, 106),
                  painter: _Chart(data, active, colors.primary),
                ),
              ),
            );
          },
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(child: Text(_md(start), style: text.bodySmall)),
            if (end != start)
              Flexible(child: Text(_md(end), style: text.bodySmall)),
          ],
        ),
      ],
    );
    Widget entry(Habit? habit, String subtitle) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: habit == null ? null : habitMark(habit),
      title: Text(habit?.name ?? '已删除习惯', style: text.bodyLarge),
      subtitle: Text(subtitle),
      onTap: habit == null
          ? null
          : () => showHabit(context, widget.state, habit),
    );
    return ListView(
      key: const PageStorageKey('stats-list'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 108),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('统计', style: text.headlineMedium),
            TextButton.icon(
              onPressed: () => _pickRange(start, end),
              icon: const Icon(Icons.date_range_outlined),
              label: Text(range == null ? '自定义' : '修改时段'),
            ),
          ],
        ),
        Text(
          '${dateKeyLocal(start)} 至 ${dateKeyLocal(end)}',
          style: text.bodyMedium,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          children: [
            for (final n in [7, 30, 90, 365])
              ChoiceChip(
                label: Text('$n 天'),
                selected: range == null && days == n,
                showCheckmark: false,
                onSelected: (_) => _change(() {
                  days = n;
                  custom = null;
                  selected = null;
                }),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Panel(
          child: LayoutBuilder(
            builder: (context, box) {
              final minColumn = 8 * MediaQuery.textScalerOf(context).scale(14);
              final cols = box.maxWidth >= math.max(600, 4 * minColumn)
                  ? 4
                  : box.maxWidth >= 2 * minColumn
                  ? 2
                  : 1;
              return Wrap(
                runSpacing: 18,
                children: [
                  for (final w in [
                    metric(
                      '养成达成率',
                      _rate(stats.goalRatePercent),
                      '${stats.goalMetCycles} / ${stats.goalEndedCycles} 个结束周期',
                      'goal',
                    ),
                    metric(
                      '克制守住率',
                      _rate(stats.quotaRatePercent),
                      '${stats.quotaHeldCycles} / ${stats.quotaEndedCycles} 个结束周期',
                      'quota',
                    ),
                    metric(
                      '记录总数',
                      '${stats.totalRecords}',
                      '所选时段内',
                      'checklist',
                    ),
                    metric(
                      '连续达成',
                      '${index.currentGoalStreak} 天',
                      '每日养成计划日',
                      'trophy',
                    ),
                  ])
                    SizedBox(width: box.maxWidth / cols, child: w),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('记录趋势', style: text.titleMedium),
                  TextButton.icon(
                    icon: Icon(
                      heat ? Icons.show_chart : Icons.calendar_month_outlined,
                    ),
                    onPressed: () => _change(() => heat = !heat),
                    label: Text(
                      heat ? (counts.length <= 14 ? '柱状图' : '曲线') : '日历',
                    ),
                  ),
                ],
              ),
              if (heat)
                _Calendar(
                  start: start,
                  values: counts,
                  active: active,
                  select: select,
                )
              else
                chart(counts, '次'),
              const Divider(height: 28),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('当日记录', style: text.titleMedium),
                  TextButton(
                    onPressed: () async {
                      final result = await showLunarDatePicker(
                        context: context,
                        firstDate: start,
                        lastDate: end,
                        initialDate: day,
                        helpText: '查看某日记录',
                      );
                      if (mounted && result != null) {
                        setState(() => selected = result);
                      }
                    },
                    child: Text(dateKeyLocal(day)),
                  ),
                ],
              ),
              Text('农历 ${lunarDay(day).full}', style: text.bodySmall),
              const SizedBox(height: 8),
              if (events.isEmpty) const Text('这一天还没有记录。'),
              for (final e in events)
                entry(
                  names[e.habitId],
                  '${_time(e)}  ·  ${e.note.isNotEmpty
                      ? e.note
                      : names[e.habitId]?.type == HabitType.quota
                      ? '使用 1 次额度'
                      : '记录 1 次'}',
                ),
            ],
          ),
        ),
        if (rounds > 0) ...[
          const SizedBox(height: 14),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                metric(
                  '专注',
                  '${seconds ~/ 60} 分钟',
                  '$rounds 轮 · 自动打卡 $recorded 次',
                  'quick',
                ),
                const SizedBox(height: 14),
                chart(minutes, '分钟'),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('本周复盘', style: text.titleMedium),
              const SizedBox(height: 8),
              if (review.hasComparison) ...[
                Text('可比养成达成率  ${_rate(review.currentRatePercent)}'),
                Text(
                  '${_md(review.currentStart)}至${_md(review.currentEnd)}完成 ${review.completedCount} / ${review.scheduledCount} 项，上周同期完成 ${review.previousCompletedCount} 项。',
                ),
              ] else
                Text(review.hasEndedDays ? '两周还没有共同的养成计划日。' : '本周首个计划日尚未结束。'),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('逐习惯摘要', style: text.titleMedium),
              const SizedBox(height: 8),
              if (stats.summaries.isEmpty)
                const Text('创建习惯后可以在此查看达成情况。')
              else
                Text(
                  '所选时段内完成 ${stats.oneTimeGoalCompletedCount} 项一次性目标。',
                  style: text.bodyMedium,
                ),
              for (final s in stats.summaries) entry(s.habit, _summary(s)),
            ],
          ),
        ),
      ],
    );
  }

  String _time(HabitEvent event) {
    final t = DateTime.fromMillisecondsSinceEpoch(event.occurredAtEpochMillis);
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  String _summary(HabitStatSummary s) {
    final count = '记录 ${s.recordCount} 次';
    if (s.habit.period == PeriodType.once) {
      return s.habit.type == HabitType.goal
          ? '$count · 完成 ${s.oneTimeCompletedCount} 项'
          : count;
    }
    final unit = switch (s.habit.period) {
      PeriodType.weekly => '周',
      PeriodType.monthly => '月',
      _ => '天',
    };
    final label = s.habit.type == HabitType.goal ? '达成' : '守住';
    return '$count · $label ${s.metCycleCount} / ${s.endedCycleCount} 个周期\n连续 ${s.streak.current} $unit · 最长 ${s.streak.longest} $unit';
  }
}

class _Calendar extends StatelessWidget {
  const _Calendar({
    required this.start,
    required this.values,
    required this.active,
    required this.select,
  });
  final DateTime start;
  final List<int> values;
  final int active;
  final ValueChanged<int> select;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final day = _shift(start, active);
    final first = math.max(0, active - day.day + 1);
    final last = math.min(
      values.length - 1,
      active - day.day + DateUtils.getDaysInMonth(day.year, day.month),
    );
    final gap = _shift(start, first).weekday - 1;
    final peak = math.max(1, values.reduce(math.max));
    final text = Theme.of(context).textTheme.bodySmall;
    final width = math.max(
      32.0,
      MediaQuery.textScalerOf(context).scale(22) + 10,
    );
    Widget cell(int i) {
      if (i < first || i > last) return const SizedBox.shrink();
      final d = _shift(start, i);
      final value = values[i];
      final lunar = lunarDay(d);
      final selected = active == i;
      final bg = selected
          ? colors.primary
          : colors.primary.withValues(alpha: 0.04 + 0.24 * value / peak);
      return Semantics(
        button: true,
        selected: selected,
        label: '${dateKeyLocal(d)}，农历${lunar.full}，$value 次记录',
        child: InkWell(
          onTap: () => select(i),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            margin: const EdgeInsets.all(2),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: ExcludeSemantics(
              child: lunarCellLabel(d, lunar, colors, selected),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            IconButton(
              tooltip: '上个月',
              onPressed: first == 0 ? null : () => select(first - 1),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                '${_md(day)} · ${values[active]} 次',
                textAlign: TextAlign.center,
              ),
            ),
            IconButton(
              tooltip: '下个月',
              onPressed: last == values.length - 1
                  ? null
                  : () => select(last + 1),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: math.max(box.maxWidth, 7 * width),
              child: Column(
                children: [
                  Row(
                    children: [
                      for (final name in '一二三四五六日'.split(''))
                        Expanded(
                          child: Center(child: Text(name, style: text)),
                        ),
                    ],
                  ),
                  for (var i = first - gap; i <= last; i += 7)
                    SizedBox(
                      height: math.max(48, width),
                      child: Row(
                        children: [
                          for (var n = 0; n < 7; n++)
                            Expanded(child: cell(i + n)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Chart extends CustomPainter {
  const _Chart(this.values, this.active, this.color);
  final List<int> values;
  final int active;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final peak = math.max(1, values.reduce(math.max));
    final bottom = size.height - 10;
    final pen = Paint()..color = color.withValues(alpha: .14);
    for (final y in [10.0, size.height / 2, bottom]) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), pen);
    }
    // Bamboo internodes are purely decorative. Stalk height encodes the count.
    if (values.length <= 14) {
      final pitch = size.width / values.length;
      final w = math.min(16.0, pitch * .52);
      for (var i = 0; i < values.length; i++) {
        final x = pitch * (i + .5),
            top = bottom - (bottom - 10) * values[i] / peak;
        pen.color = i == active ? color : color.withValues(alpha: .48);
        if (values[i] > 0) {
          for (var base = bottom; base > top; base -= 22) {
            final y = base - top <= 25 ? top : base - 20;
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTRB(x - w / 2, y, x + w / 2, base),
                const Radius.circular(3),
              ),
              pen,
            );
            if (y == top) break;
          }
        } else {
          canvas.drawCircle(Offset(x, bottom), 2, pen);
        }
        if (i == active) canvas.drawCircle(Offset(x, top - 6), 3, pen);
      }
      return;
    }
    Offset point(int i) => Offset(
      values.length == 1
          ? size.width / 2
          : 6 + i * (size.width - 12) / (values.length - 1),
      bottom - (bottom - 10) * values[i] / peak,
    );
    final path = Path()..addPolygon(List.generate(values.length, point), false);
    final area = Path.from(path)
      ..lineTo(point(values.length - 1).dx, bottom)
      ..lineTo(point(0).dx, bottom)
      ..close();
    final fill = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [color.withValues(alpha: .2), color.withValues(alpha: .01)],
    );
    canvas.drawPath(
      area,
      Paint()..shader = fill.createShader(Offset.zero & size),
    );
    final p = point(active);
    canvas.drawLine(
      Offset(p.dx, 6),
      Offset(p.dx, bottom),
      pen..color = color.withValues(alpha: .48),
    );
    canvas.drawPath(
      path,
      pen
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 2,
    );
    canvas.drawCircle(p, 4, pen..style = PaintingStyle.fill);
  }

  @override
  bool shouldRepaint(_Chart old) =>
      values != old.values || active != old.active || color != old.color;
}
