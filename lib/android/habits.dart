import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/app_state.dart';
import '../core/theme/habit_colors.dart';
import '../domain/cycle.dart';
import '../domain/habit_rules.dart';
import '../domain/habit_templates.dart';
import '../domain/icon_catalog.dart';
import '../domain/models.dart';
import 'common.dart';
import 'icon_picker.dart';
import 'lunar_picker.dart';

const _periods = {
  PeriodType.daily: '每天',
  PeriodType.weekly: '每周',
  PeriodType.monthly: '每月',
  PeriodType.once: '一次性',
};
const _days = [1, 2, 3, 4, 5, 6, 7];

// Keep a full row when possible, otherwise split evenly on compact screens.
Widget _optionRow({required List<Widget> children}) => LayoutBuilder(
  builder: (context, box) {
    final count = children.length;
    final columns = box.maxWidth >= count * 42 ? count : (count + 1) ~/ 2;
    return Wrap(
      alignment: WrapAlignment.center,
      children: [
        for (final child in children)
          SizedBox(width: box.maxWidth / columns, child: child),
      ],
    );
  },
);

Future<void> editHabit(
  BuildContext context,
  AppState state, {
  Habit? habit,
  HabitTemplate? template,
  HabitType type = HabitType.goal,
}) => Navigator.push<void>(
  context,
  MaterialPageRoute(builder: (_) => _Editor(state, habit, type, template)),
);

Future<void> showHabit(BuildContext context, AppState state, Habit habit) =>
    Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => _Detail(state, habit.id!)),
    );

Future<void> manageHabits(BuildContext context, AppState state) =>
    Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => _Management(state)),
    );

String _message(Object error) => switch (error) {
  ArgumentError(:final message) => message.toString(),
  StateError(:final message) => message,
  _ => '操作失败，请稍后重试',
};

String _label(Habit h) =>
    '${h.type == HabitType.goal ? '养成' : '克制'} · ${_periods[h.period]} ${h.target} 次';

class _Editor extends StatefulWidget {
  const _Editor(this.state, this.habit, this.type, this.template);
  final HabitTemplate? template;
  final AppState state;
  final Habit? habit;
  final HabitType type;
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  late final original = widget.habit;
  late final name = TextEditingController(
    text: original?.name ?? widget.template?.name,
  );
  late final target = TextEditingController(
    text: '${original?.target ?? widget.template?.target ?? 1}',
  );
  late final threshold = TextEditingController(
    text: '${original?.fixedThreshold ?? 1}',
  );
  late var period =
      original?.period ?? widget.template?.period ?? PeriodType.daily;
  late var type = original?.type ?? widget.template?.type ?? widget.type;
  late var fixed = original?.thresholdMode == ThresholdMode.fixed;
  late var days = (original?.weekdays ?? widget.template?.weekdays ?? _days)
      .toSet();
  late var color = habitColorOptionFor(original?.colorToken ?? 'sky').token;
  late String? iconId = validIconId(original?.iconId);
  late final reminders = widget.state.reminders
      .where((r) => r.habitId == original?.id)
      .toList();
  bool saving = false;
  String? error;

  @override
  void dispose() {
    name.dispose();
    target.dispose();
    threshold.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (saving) return;
    setState(() {
      saving = true;
      error = null;
    });
    final state = widget.state;
    final manual = type == HabitType.quota && fixed;
    final now = DateTime.now().millisecondsSinceEpoch;
    final habit = Habit(
      id: original?.id,
      name: name.text.trim(),
      type: type,
      period: period,
      target: int.tryParse(target.text) ?? 0,
      colorToken: color,
      iconId: iconId,
      thresholdMode: manual ? ThresholdMode.fixed : ThresholdMode.auto,
      fixedThreshold: manual ? int.tryParse(threshold.text) : null,
      weekdays: period == PeriodType.daily ? (days.toList()..sort()) : _days,
      createdAt: original?.createdAt ?? now,
      updatedAt: now,
    );
    try {
      validateHabit(habit);
      final notify = reminders.any((r) => r.enabled);
      if (notify &&
          state.notificationCapability == PermissionCapability.unavailable) {
        await state.requestNotificationPermission();
      }
      if (!mounted) return;
      if (original == null) {
        await state.createHabit(habit: habit, newReminders: reminders);
      } else {
        await state.updateHabit(habit: habit, newReminders: reminders);
      }
      if (!mounted) return;
      notice(
        context,
        notify &&
                state.notificationCapability == PermissionCapability.unavailable
            ? '已保存，需在系统设置中开启通知'
            : '习惯已保存',
      );
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        notice(context, _message(e));
        setState(() {
          error = _message(e);
          saving = false;
        });
      }
    }
  }

  Future<void> addTime([Reminder? current]) async {
    final value = current?.minuteOfDay ?? 540;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: value ~/ 60, minute: value % 60),
    );
    if (time == null || !mounted) return;
    final minutes = time.hour * 60 + time.minute;
    if (reminders.any((r) => r != current && r.minuteOfDay == minutes)) {
      notice(context, '这个时间已添加');
      return;
    }
    setState(() {
      reminders.remove(current);
      reminders.add(
        Reminder(
          habitId: original?.id ?? 0,
          minuteOfDay: minutes,
          enabled: current?.enabled ?? true,
        ),
      );
      reminders.sort((a, b) => a.minuteOfDay.compareTo(b.minuteOfDay));
    });
  }

  Widget number(String label, TextEditingController controller) => TextField(
    controller: controller,
    decoration: InputDecoration(labelText: label),
    keyboardType: TextInputType.number,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(3),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final quota = type == HabitType.quota;
    return Scaffold(
      appBar: AppBar(
        title: Text(original == null ? '新建习惯' : '编辑习惯'),
        actions: [
          IconButton(
            tooltip: '保存',
            onPressed: saving ? null : save,
            icon: const Icon(Icons.check_rounded),
          ),
        ],
      ),
      body: CloudBackdrop(
        child: SafeArea(
          child: AbsorbPointer(
            absorbing: saving,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 12,
                    children: [
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final t in HabitType.values)
                            ChoiceChip(
                              label: Text(t == HabitType.goal ? '养成' : '克制'),
                              selected: t == type,
                              onSelected: (_) => setState(() => type = t),
                            ),
                        ],
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 12,
                        children: [
                          ValueListenableBuilder(
                            valueListenable: name,
                            builder: (_, value, _) => IconPickerButton(
                              selected: iconId,
                              automatic: iconForName(value.text, type),
                              onChanged: (id) => setState(() => iconId = id),
                            ),
                          ),
                          Expanded(
                            child: TextField(
                              controller: name,
                              maxLength: 40,
                              decoration: const InputDecoration(
                                labelText: '习惯名称',
                              ),
                              textInputAction: TextInputAction.next,
                            ),
                          ),
                        ],
                      ),
                      if (original == null)
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final t in habitTemplates.where(
                              (t) => t.type == type,
                            ))
                              ActionChip(
                                label: Text(t.name),
                                tooltip: t.description,
                                onPressed: () => setState(() {
                                  name.text = t.name;
                                  target.text = t.target.toString();
                                  period = t.period;
                                  days = t.weekdays.toSet();
                                  fixed = false;
                                }),
                              ),
                          ],
                        ),
                      const Text('标识色'),
                      _optionRow(
                        children: [
                          for (final c in habitColorOptions)
                            IconButton(
                              padding: EdgeInsets.zero,
                              tooltip: c.token == 'sage' ? '雾紫' : c.label,
                              isSelected: color == c.token,
                              onPressed: () => setState(() => color = c.token),
                              icon: CircleAvatar(
                                backgroundColor: pandaColor(c.token),
                                radius: 14,
                                child: color == c.token
                                    ? const Icon(
                                        Icons.check,
                                        size: 20,
                                        color: Colors.black87,
                                      )
                                    : null,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Panel(
                  child: Column(
                    spacing: 12,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('周期'),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final p in _periods.entries)
                            ChoiceChip(
                              label: Text(p.value),
                              selected: period == p.key,
                              onSelected: (_) => setState(() => period = p.key),
                            ),
                        ],
                      ),
                      if (period == PeriodType.daily)
                        _optionRow(
                          children: [
                            for (final i in _days)
                              Center(
                                child: FilterChip(
                                  labelPadding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                  label: Text('一二三四五六日'[i - 1]),
                                  tooltip: '星期${'一二三四五六日'[i - 1]}',
                                  selected: days.contains(i),
                                  showCheckmark: false,
                                  onSelected: (on) => setState(
                                    () => on ? days.add(i) : days.remove(i),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      number(quota ? '额度（次）' : '目标次数', target),
                      if (quota) ...[
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('固定提醒阈值'),
                          subtitle: fixed ? null : const Text('自动按额度的 20% 提醒'),
                          value: fixed,
                          onChanged: (on) => setState(() => fixed = on),
                        ),
                        if (fixed) number('剩余几次时提醒', threshold),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('定时提醒'),
                      for (final r in reminders)
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            TextButton(
                              onPressed: () => addTime(r),
                              child: Text(r.timeLabel),
                            ),
                            Semantics(
                              label: '启用 ${r.timeLabel} 提醒',
                              child: Switch(
                                value: r.enabled,
                                onChanged: (on) => setState(
                                  () => reminders[reminders.indexOf(r)] = r
                                      .copyWith(enabled: on),
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: '移除 ${r.timeLabel}',
                              onPressed: () =>
                                  setState(() => reminders.remove(r)),
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                          ],
                        ),
                      TextButton.icon(
                        onPressed: addTime,
                        icon: const Icon(Icons.add_alarm),
                        label: const Text('添加提醒'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                FilledButton(
                  onPressed: saving ? null : save,
                  child: Text(
                    saving
                        ? '保存中…'
                        : original == null
                        ? '创建习惯'
                        : '保存修改',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<String?> _note(
  BuildContext context,
  String title, {
  String initial = '',
  String action = '保存',
}) {
  var value = initial;
  return showDialog<String>(
    context: context,
    builder: (dialog) => AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      title: Text(title),
      scrollable: true,
      content: TextFormField(
        initialValue: initial,
        minLines: 2,
        maxLines: 5,
        maxLength: 500,
        decoration: const InputDecoration(labelText: '备注（选填）'),
        onChanged: (s) => value = s,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialog, value),
          child: Text(action),
        ),
      ],
    ),
  );
}

class _Detail extends StatefulWidget {
  const _Detail(this.state, this.id);
  final AppState state;
  final int id;
  @override
  State<_Detail> createState() => _DetailState();
}

class _DetailState extends State<_Detail> {
  bool busy = false;
  AppState get state => widget.state;

  Future<void> run(Future<void> Function() operation) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await operation();
    } catch (e) {
      if (mounted) notice(context, _message(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> record(Habit h, {bool pick = false}) async {
    final now = dateOnly(DateTime.now());
    DateTime? day = now;
    if (pick) {
      final first = dateOnly(DateTime.fromMillisecondsSinceEpoch(h.createdAt));
      if (first.isAfter(now)) throw StateError('习惯尚未开始');
      day = await showLunarDatePicker(
        context: context,
        firstDate: first,
        lastDate: now,
        initialDate: now,
      );
      if (day == null || !mounted) return;
    }
    validateRecordDay(h, day, now);
    final note = await _note(
      context,
      dateKeyLocal(day),
      action: pick ? '补记' : '记录',
    );
    if (note == null || !mounted) return;
    final ok = await state.recordForDate(h, day, note: note);
    if (mounted) notice(context, ok ? '已记录' : '本周期已完成或正在记录');
  }

  Widget history(HabitEvent e) {
    final date = dateKeyLocal(eventLocalDate(e));
    final time = TimeOfDay.fromDateTime(
      DateTime.fromMillisecondsSinceEpoch(e.occurredAtEpochMillis),
    );
    return ListTile(
      title: Text('$date  ${time.format(context)}'),
      subtitle: e.note.isEmpty ? null : Text(e.note),
      onTap: () => run(() async {
        final note = await _note(context, '编辑备注', initial: e.note);
        if (note != null) await state.updateEventNote(e, note);
      }),
      trailing: IconButton(
        tooltip: '删除记录',
        icon: const Icon(Icons.delete_outline),
        onPressed: () => run(() async {
          if (await confirm(
            context,
            '删除记录？',
            '将删除 $date 的这条记录和备注。',
            action: '删除',
          )) {
            await state.deleteHistoryEvent(e);
          }
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final h = state.habits.where((h) => h.id == widget.id).firstOrNull;
      if (h == null) return const Scaffold(body: SizedBox.shrink());
      final now = DateTime.now();
      final events = state.events.where((e) => e.habitId == widget.id).toList()
        ..sort((a, b) {
          final time = b.occurredAtEpochMillis.compareTo(
            a.occurredAtEpochMillis,
          );
          return time != 0 ? time : (b.id ?? 0).compareTo(a.id ?? 0);
        });
      final cycle = currentStateFor(h, events, now);
      return Scaffold(
        appBar: AppBar(
          title: const Text('习惯详情'),
          actions: [
            if (!cycle.completed)
              IconButton(
                tooltip: '编辑习惯',
                onPressed: busy
                    ? null
                    : () => editHabit(context, state, habit: h),
                icon: const Icon(Icons.edit_outlined),
              ),
          ],
        ),
        body: CloudBackdrop(
          child: SafeArea(
            child: AbsorbPointer(
              absorbing: busy,
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: events.length + 1,
                itemBuilder: (context, index) {
                  if (index > 0) return history(events[index - 1]);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: [
                      Panel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 10,
                          children: [
                            habitMark(h),
                            Text(
                              h.name,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            Text(
                              '${_label(h)} · ${h.isArchived ? '已归档' : '本期已记 ${cycle.count} 次'}',
                            ),
                            if (!h.isArchived)
                              LinearProgressIndicator(
                                value: cycle.ratio.clamp(0.0, 1.0),
                                semanticsLabel: '本期进度',
                              ),
                            if (h.type == HabitType.quota)
                              Text(
                                cycle.remaining < 0
                                    ? '超出 ${-cycle.remaining} 次'
                                    : '剩余 ${cycle.remaining} 次',
                              ),
                            if (cycle.completed) const Text('本期已完成，撤销后可编辑。'),
                            if (!h.isArchived)
                              Wrap(
                                spacing: 8,
                                children: [
                                  if (isHabitScheduledOn(h, now) &&
                                      allowsRecord(cycle))
                                    FilledButton(
                                      onPressed: () => run(() => record(h)),
                                      child: Text(
                                        h.type == HabitType.goal ? '打卡' : '记一次',
                                      ),
                                    ),
                                  OutlinedButton(
                                    onPressed: () =>
                                        run(() => record(h, pick: true)),
                                    child: const Text('补记'),
                                  ),
                                  if (allowsUndo(cycle))
                                    TextButton(
                                      onPressed: () => run(() async {
                                        final ok = await state.undo(h);
                                        if (mounted) {
                                          notice(
                                            this.context,
                                            ok ? '已撤销' : '记录已变更',
                                          );
                                        }
                                      }),
                                      child: const Text('撤销最近一次'),
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton(
                            onPressed: () =>
                                run(() => state.setArchived(h, !h.isArchived)),
                            child: Text(h.isArchived ? '恢复习惯' : '归档习惯'),
                          ),
                          TextButton(
                            onPressed: () => run(() async {
                              final remove = await confirm(
                                context,
                                '删除「${h.name}」？',
                                '将永久删除这个习惯的所有记录及提醒。',
                                action: '删除',
                              );
                              if (!remove) return;
                              await state.deleteHabit(h);
                              if (mounted) Navigator.pop(this.context);
                            }),
                            child: Text(
                              '删除习惯',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${events.length} 条记录',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (events.isNotEmpty) const Text('点按记录可编辑备注。'),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _Management extends StatelessWidget {
  const _Management(this.state);
  final AppState state;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('习惯管理'),
      actions: [
        IconButton(
          tooltip: '新建习惯',
          onPressed: () => editHabit(context, state),
          icon: const Icon(Icons.add),
        ),
      ],
    ),
    body: CloudBackdrop(
      child: SafeArea(
        child: ListenableBuilder(
          listenable: state,
          builder: (context, _) {
            final active = state.activeHabits;
            final archived = state.habits.where((h) => h.isArchived);
            if (state.habits.isEmpty) {
              return Center(
                child: FilledButton(
                  onPressed: () => editHabit(context, state),
                  child: const Text('添加第一个习惯'),
                ),
              );
            }
            Widget row(Habit h, [int? index]) => ListTile(
              key: ValueKey(h.id),
              leading: habitMark(h),
              title: Text(h.name),
              subtitle: Text(_label(h)),
              onTap: () => showHabit(context, state, h),
              trailing: index == null
                  ? const Icon(Icons.chevron_right)
                  : ReorderableDragStartListener(
                      index: index,
                      child: const SizedBox.square(
                        dimension: 48,
                        child: Icon(Icons.drag_handle, semanticLabel: '拖动排序'),
                      ),
                    ),
            );
            return ReorderableListView.builder(
              padding: const EdgeInsets.all(12),
              header: active.isEmpty ? null : const Text('进行中 · 拖动右侧手柄排序'),
              footer: archived.isEmpty
                  ? null
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Divider(),
                        const Text('已归档'),
                        for (final h in archived) row(h),
                      ],
                    ),
              buildDefaultDragHandles: false,
              itemCount: active.length,
              itemBuilder: (_, i) => row(active[i], i),
              onReorderItem: (from, to) async {
                if (from == to) return;
                final ids = active.map((h) => h.id!).toList();
                ids.insert(to, ids.removeAt(from));
                try {
                  await state.reorderHabits(ids);
                } catch (e) {
                  if (context.mounted) notice(context, _message(e));
                }
              },
            );
          },
        ),
      ),
    ),
  );
}
