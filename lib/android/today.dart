import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/app_state.dart';
import '../core/app_identity.dart';
import '../domain/cycle.dart';
import '../domain/habit_rules.dart';
import '../domain/habit_templates.dart';
import '../domain/models.dart';
import 'common.dart';
import 'habits.dart';
import 'lunar_dates.dart';
import 'lunar_picker.dart';
import 'planner.dart';

class TodayPage extends StatefulWidget {
  const TodayPage({super.key, required this.state});
  final AppState state;
  @override
  State<TodayPage> createState() => _TodayPageState();
}

const _days = '一二三四五六日';
const _periods = ['每日', '每周', '每月', '一次性'];

class _TodayPageState extends State<TodayPage> {
  AppState get state => widget.state;
  final today = dateOnly(DateTime.now());
  late DateTime day = today;
  final filters = <HabitType, int>{};
  int count(Habit habit, DateTime d) => state.history.count(habit, d);

  Future<void> pick() async {
    final first = state.habits.fold(today, (d, h) {
      final created = dateOnly(
        DateTime.fromMillisecondsSinceEpoch(h.createdAt),
      );
      return created.isBefore(d) ? created : d;
    });
    final selected = await showLunarDatePicker(
      context: context,
      initialDate: day.isBefore(first) ? first : day,
      firstDate: first,
      lastDate: today,
      browse: true,
    );
    if (selected != null && mounted) setState(() => day = selected);
  }

  Future<void> record(Habit h, {HabitEvent? undo}) async {
    try {
      if (undo != null) {
        await state.deleteHistoryEvent(undo);
      } else if (!await state.recordForDate(h, day)) {
        if (mounted) notice(context, '当前没有可操作的记录');
        return;
      }
      if (!mounted) return;
      HapticFeedback.selectionClick();
      if (undo != null) notice(context, '已撤销最近一次');
    } catch (e) {
      if (mounted) {
        notice(
          context,
          e is ArgumentError ? e.message.toString() : '没有保存成功，请重试',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final active = state.activeHabits;
    final scheduled = active.where((h) => isHabitScheduledOn(h, day)).toList();
    final goals = scheduled.where((h) => h.type == HabitType.goal).toList();
    final done = goals.where((h) => count(h, day) >= h.target).length;
    final off = active.where((h) => !isHabitScheduledOn(h, day)).toList();
    final now = day == today;
    final lunar = lunarDay(day);
    final compact =
        MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(14) > 17;
    final short = MediaQuery.sizeOf(context).height <= 620;
    final timer = state.planner['timer'];
    return ListView(
      key: const PageStorageKey('today-scroll'),
      padding: EdgeInsets.fromLTRB(16, short ? 2 : 8, 16, 108),
      children: [
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: now
                    ? Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 8,
                            children: [
                              const HabitLogo(size: 34),
                              Text(androidAppName, style: text.titleLarge),
                            ],
                          ),
                        ),
                      )
                    : TextButton.icon(
                        onPressed: () => setState(() => day = today),
                        icon: const Icon(Icons.arrow_back_rounded, size: 18),
                        label: const Text('回今天'),
                      ),
              ),
            ),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: Tooltip(
                  message: '选择日期',
                  child: TextButton.icon(
                    onPressed: pick,
                    style: TextButton.styleFrom(
                      foregroundColor: colors.onSurface,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    icon: const Icon(Icons.calendar_month_outlined, size: 18),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('${day.month}月${day.day}日'),
                    ),
                  ),
                ),
              ),
            ),
            GlassPress(
              child: IconButton.filledTonal(
                tooltip: '管理习惯',
                onPressed: () => manageHabits(context, state),
                icon: const Icon(Icons.tune_rounded, size: 21),
              ),
            ),
          ],
        ),
        Stack(
          alignment: Alignment.centerLeft,
          children: [
            Positioned.fill(
              child: Align(
                alignment: Alignment.bottomRight,
                child: FractionallySizedBox(
                  widthFactor: compact ? .36 : .43,
                  child: Image.asset(
                    'assets/android/panda.png',
                    fit: BoxFit.contain,
                    alignment: Alignment.bottomRight,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ),
            FractionallySizedBox(
              widthFactor: compact ? .64 : .57,
              child: Padding(
                padding: short
                    ? const EdgeInsets.fromLTRB(8, 4, 0, 8)
                    : const EdgeInsets.fromLTRB(6, 8, 0, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (lunar.full.isNotEmpty)
                      Semantics(
                        label: '农历${lunar.full}',
                        excludeSemantics: true,
                        child: Wrap(
                          spacing: 8,
                          children: [
                            for (final (index, part)
                                in lunar.full.split(' · ').indexed)
                              Text(
                                index == 0 ? '农历$part' : part,
                                style: index == 0
                                    ? text.bodySmall
                                    : text.bodySmall?.copyWith(
                                        color: colors.primary,
                                      ),
                              ),
                          ],
                        ),
                      ),
                    SizedBox(height: short ? 2 : 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        now ? '今日计划' : '当日计划',
                        style: text.headlineMedium?.copyWith(
                          fontSize: compact ? 25 : 29,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    SizedBox(height: short ? 2 : 4),
                    Text(
                      goals.isEmpty
                          ? (active.isEmpty ? '从一件小事开始' : '这天没有养成计划')
                          : '已完成 $done / ${goals.length} 项',
                      style: text.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    SizedBox(height: short ? 4 : 10),
                    GlassPress(
                      child: FilledButton.icon(
                        onPressed: () => quickFocus(context, state),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        icon: actionArt('quick', size: 22),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(timer != null ? '查看计时' : '先做 5 分钟'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (!short) const SizedBox(height: 6),
        _week(active),
        if (active.isEmpty) ...[
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: Text('选一个习惯开始', style: text.titleMedium),
          ),
          _suggestions(compact),
        ] else ...[
          for (final type in HabitType.values)
            if (scheduled.any((h) => h.type == type))
              ..._section(
                type,
                scheduled.where((h) => h.type == type).toList(),
              ),
          if (off.isNotEmpty)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('未安排 · ${off.length}'),
              children: [
                for (final h in off)
                  ListTile(
                    leading: habitMark(h),
                    title: Text(h.name),
                    onTap: () => showHabit(context, state, h),
                  ),
              ],
            ),
        ],
        const SizedBox(height: 18),
        DatePanel(state: state),
      ],
    );
  }

  Widget _suggestions(bool compact) {
    final colors = Theme.of(context).colorScheme;
    final tones = [
      colors.secondaryContainer,
      colors.tertiaryContainer,
      colors.primaryContainer,
    ];
    return Flex(
      direction: compact ? Axis.vertical : Axis.horizontal,
      spacing: 8,
      children: [
        for (final (i, t) in habitTemplates.take(3).indexed)
          if (compact)
            Material(
              borderRadius: BorderRadius.circular(18),
              color: colors.surface,
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                leading: templateMark(t),
                title: Text(t.name),
                trailing: const Icon(Icons.add_rounded, size: 20),
                onTap: () => editHabit(context, state, template: t),
              ),
            )
          else
            Expanded(
              child: Material(
                clipBehavior: Clip.antiAlias,
                color: colors.surface,
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  onTap: () => editHabit(context, state, template: t),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 6,
                    ),
                    child: Column(
                      spacing: 8,
                      children: [
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            Center(child: templateMark(t)),
                            Positioned(
                              right: 2,
                              top: 0,
                              child: CircleAvatar(
                                radius: 10,
                                backgroundColor: tones[i],
                                child: Icon(
                                  Icons.add_rounded,
                                  size: 15,
                                  color: i == 1
                                      ? colors.onTertiaryContainer
                                      : colors.onSecondaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            t.name,
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
      ],
    );
  }

  Widget _week(List<Habit> active) {
    final first = day.isBefore(DateTime(today.year, today.month, today.day - 6))
        ? day
        : today;
    return Panel(
      padding: const EdgeInsets.all(6),
      child: Row(
        children: [
          for (int i = 6; i >= 0; i--)
            Expanded(
              child: _date(
                DateTime(first.year, first.month, first.day - i),
                active,
              ),
            ),
        ],
      ),
    );
  }

  Widget _date(DateTime d, List<Habit> active) {
    final colors = Theme.of(context).colorScheme;
    final lunar = lunarDay(d);
    final selected = d == day;
    final num = active
        .where(
          (h) =>
              h.type == HabitType.goal &&
              h.period == PeriodType.daily &&
              isHabitScheduledOn(h, d) &&
              count(h, d) >= h.target,
        )
        .length;
    final ink = selected ? colors.onPrimary : colors.onSurface;
    final label = selected ? ink : colors.onSurfaceVariant;
    final radius = BorderRadius.circular(16);
    return Semantics(
      button: true,
      selected: selected,
      label:
          '${d.month}月${d.day}日，星期${_days[d.weekday - 1]}，${lunar.full.isEmpty ? '' : '农历${lunar.full}，'}完成 $num 项',
      child: InkWell(
        borderRadius: radius,
        onTap: () => setState(() => day = d),
        child: AnimatedContainer(
          duration: Duration(
            milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 180,
          ),
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          decoration: BoxDecoration(
            color: selected ? colors.primary : Colors.transparent,
            borderRadius: radius,
          ),
          child: ExcludeSemantics(
            child: Column(
              spacing: 2,
              children: [
                Text(
                  d == today ? '今' : _days[d.weekday - 1],
                  style: TextStyle(fontSize: 12, height: 1.25, color: label),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: lunarDayNumber(d, lunar, colors, selected, size: 17),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    lunar.short,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.3,
                      color: lunar.holiday && !selected
                          ? colors.primary
                          : label,
                      fontWeight: lunar.holiday
                          ? FontWeight.w500
                          : FontWeight.w400,
                    ),
                  ),
                ),
                Container(
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: num > 0
                        ? (selected ? ink : colors.primary)
                        : ink.withValues(alpha: .17),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _section(HabitType type, List<Habit> items) {
    final goal = type == HabitType.goal;
    final labels = goal ? ['全部', '待完成', '已完成'] : ['全部', '有余额', '已用尽'];
    final filter = filters[type] ?? 0;
    final shown = items.where(
      (h) => filter == 0 || (count(h, day) < h.target) == (filter == 1),
    );
    return [
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: Text(
              goal ? '养成' : '克制',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          PopupMenuButton<int>(
            initialValue: filter,
            tooltip: goal ? '筛选养成' : '筛选克制',
            onSelected: (v) => setState(() => filters[type] = v),
            itemBuilder: (_) => [
              for (int i = 0; i < labels.length; i++)
                PopupMenuItem(value: i, child: Text(labels[i])),
            ],
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  Text(
                    labels[filter],
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const Icon(Icons.expand_more_rounded),
                ],
              ),
            ),
          ),
        ],
      ),
      if (shown.isEmpty)
        const Panel(child: Text('当前筛选下没有习惯。'))
      else
        Panel(
          padding: const EdgeInsets.only(left: 14, right: 4),
          child: Column(
            children: [
              for (final (i, h) in shown.indexed) ...[
                if (i > 0) const Divider(height: 1, indent: 48),
                _habit(h),
              ],
            ],
          ),
        ),
    ];
  }

  Widget _habit(Habit h) {
    final n = count(h, day);
    final goal = h.type == HabitType.goal;
    final complete = goal && n >= h.target;
    final canEdit = !goal || count(h, today) < h.target;
    final colors = Theme.of(context).colorScheme;
    final canStart =
        goal && !complete && day == today && state.planner['timer'] == null;
    final subtitle = goal
        ? '$n / ${h.target} 次'
        : n > h.target
        ? '已超出 ${n - h.target} 次'
        : '剩余 ${h.target - n} 次';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => showHabit(context, state, h),
              child: Row(
                children: [
                  habitMark(h),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 3,
                      children: [
                        Text(
                          h.name,
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        Text(
                          '${_periods[h.period.index]} · $subtitle',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: complete ? colors.primary : null,
                              ),
                        ),
                        if (!goal || h.target > 1)
                          LinearProgressIndicator(
                            value: (n / h.target).clamp(0, 1),
                            minHeight: 3,
                            borderRadius: BorderRadius.circular(4),
                            color: !goal && n >= h.target
                                ? colors.error
                                : colors.primary,
                            backgroundColor: colors.secondaryContainer,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          GlassPress(
            child: IconButton(
              style: IconButton.styleFrom(
                backgroundColor: complete
                    ? colors.primary
                    : goal
                    ? colors.secondaryContainer
                    : colors.tertiaryContainer,
                foregroundColor: complete
                    ? colors.onPrimary
                    : goal
                    ? colors.onSecondaryContainer
                    : colors.onTertiaryContainer,
              ),
              onPressed: state.isRecording(h)
                  ? null
                  : complete
                  ? () => showHabit(context, state, h)
                  : () => record(h),
              tooltip: complete ? '已打卡，查看${h.name}' : '记录 ${h.name}',
              icon: Icon(
                complete
                    ? Icons.check_rounded
                    : goal
                    ? Icons.add_rounded
                    : Icons.remove_rounded,
              ),
            ),
          ),
          PopupMenuButton<Object>(
            icon: const Icon(Icons.more_horiz_rounded),
            tooltip: '更多操作 ${h.name}',
            onSelected: (v) {
              switch (v) {
                case '详情':
                  showHabit(context, state, h);
                case '专注 5 分钟':
                  quickFocus(context, state, habit: h);
                case HabitEvent event:
                  record(h, undo: event);
                case '编辑':
                  editHabit(context, state, habit: h);
              }
            },
            itemBuilder: (_) {
              // Pin the selected day's exact event while the menu is open.
              final latest = latestEventForCycle(
                state.history.onDay(day),
                h.id!,
                cycleKeyFor(h.period, day),
              );
              return [
                const PopupMenuItem(value: '详情', child: Text('详情')),
                if (canStart)
                  const PopupMenuItem(value: '专注 5 分钟', child: Text('专注 5 分钟')),
                if (latest != null)
                  PopupMenuItem(value: latest, child: const Text('撤销最近一次')),
                if (canEdit)
                  const PopupMenuItem(value: '编辑', child: Text('编辑')),
              ];
            },
          ),
        ],
      ),
    );
  }
}
