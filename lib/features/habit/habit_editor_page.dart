import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../core/theme/habit_colors.dart';
import '../../core/theme/xingzhi_tokens.dart';
import '../../core/widgets/xz_button.dart';
import '../../core/widgets/xz_dialogs.dart';
import '../../core/widgets/xz_picker.dart';
import '../../core/widgets/xz_stepper.dart';
import '../../core/widgets/xz_text_field.dart';
import '../../core/widgets/xz_time_picker.dart';
import '../../core/widgets/xz_toast.dart';
import '../../core/widgets/xz_switch.dart';
import '../../core/widgets/xz_pressable.dart';
import '../../domain/models.dart';
import '../../domain/reminder_rules.dart';

class HabitEditorPage extends StatefulWidget {
  const HabitEditorPage({
    super.key,
    required this.state,
    this.habit,
    this.initialType,
  });

  final AppState state;
  final Habit? habit;
  final HabitType? initialType;

  @override
  State<HabitEditorPage> createState() => _HabitEditorPageState();
}

class _HabitEditorPageState extends State<HabitEditorPage> {
  late final TextEditingController _nameController;
  late HabitType _type;
  late PeriodType _period;
  late int _target;
  late ThresholdMode _thresholdMode;
  late int _fixedThreshold;
  late String _colorToken;
  late List<int> _reminderMinutes;
  late bool _remindersEnabled;
  String? _nameError;
  bool _saving = false;

  bool get _isEditing => widget.habit != null;

  @override
  void initState() {
    super.initState();
    final habit = widget.habit;
    _nameController = TextEditingController(text: habit?.name ?? '');
    _type = habit?.type ?? widget.initialType ?? HabitType.goal;
    _period = habit?.period ?? PeriodType.daily;
    _target = habit?.effectiveTarget ?? 1;
    _thresholdMode = habit?.thresholdMode ?? ThresholdMode.auto;
    _fixedThreshold = habit?.fixedThreshold ?? 1;
    _colorToken = habitColorOptionFor(
      habit?.colorToken ?? (_type == HabitType.quota ? 'wheat' : 'sky'),
    ).token;
    final existingReminders =
        widget.state.reminders
            .where((item) => item.habitId == habit?.id)
            .toList()
          ..sort((a, b) => a.minuteOfDay.compareTo(b.minuteOfDay));
    _reminderMinutes = normalizeReminderMinutes(
      existingReminders.map((item) => item.minuteOfDay),
    );
    _remindersEnabled = existingReminders.any((item) => item.enabled);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = '请输入习惯名称');
      return;
    }
    if (name.length > 40) {
      setState(() => _nameError = '名称不能超过 40 个字');
      return;
    }
    if (_target < 1 || _target > 999) {
      showXzToast(context, '次数必须在 1 到 999 之间');
      return;
    }
    if (!habitColorOptions.any((item) => item.token == _colorToken)) {
      showXzToast(context, '请选择有效的标识色');
      return;
    }
    final reminderMinutes = normalizeReminderMinutes(_reminderMinutes);
    if (reminderMinutes.length != _reminderMinutes.length) {
      showXzToast(context, '提醒时间无效，请重新设置');
      return;
    }
    final fixedThreshold = _fixedThreshold.clamp(1, _target);
    setState(() {
      _nameError = null;
      _saving = true;
    });
    try {
      if (_remindersEnabled &&
          _reminderMinutes.isNotEmpty &&
          widget.state.notificationCapability ==
              PermissionCapability.unavailable) {
        await widget.state.requestNotificationPermission();
      }
      final old = widget.habit;
      final now = DateTime.now().millisecondsSinceEpoch;
      final habit = Habit(
        id: old?.id,
        name: name,
        type: _type,
        period: _period,
        target: _target,
        colorToken: _colorToken,
        thresholdMode: _type == HabitType.quota
            ? _thresholdMode
            : ThresholdMode.auto,
        fixedThreshold:
            _type == HabitType.quota && _thresholdMode == ThresholdMode.fixed
            ? fixedThreshold
            : null,
        lastWarnedCycleKey: old?.lastWarnedCycleKey,
        createdAt: old?.createdAt ?? now,
        updatedAt: now,
      );
      final editedReminders = [
        for (final minute in reminderMinutes)
          Reminder(
            habitId: old?.id ?? -1,
            minuteOfDay: minute,
            enabled: _remindersEnabled,
          ),
      ];
      if (old == null) {
        await widget.state.createHabit(
          habit: habit,
          newReminders: editedReminders,
        );
      } else {
        await widget.state.updateHabit(
          habit: habit,
          newReminders: editedReminders,
        );
      }
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) showXzToast(context, '保存失败：$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addReminder() async {
    final selected = await showXzTimePicker(
      context,
      initialMinuteOfDay: _reminderMinutes.isEmpty
          ? 9 * 60
          : _reminderMinutes.last,
    );
    if (!mounted || selected == null) return;
    if (_reminderMinutes.contains(selected)) {
      showXzToast(context, '这个提醒时间已经存在');
      return;
    }
    setState(() {
      _remindersEnabled = true;
      _reminderMinutes = [..._reminderMinutes, selected]..sort();
    });
  }

  Future<void> _toggleReminders(bool enabled) async {
    if (enabled && _reminderMinutes.isEmpty) {
      await _addReminder();
      return;
    }
    setState(() => _remindersEnabled = enabled);
  }

  Future<void> _delete() async {
    final habit = widget.habit;
    if (habit == null) return;
    final confirmed = await showDeleteHabitDialog(context, habit.name);
    if (!confirmed || !mounted) return;
    setState(() => _saving = true);
    try {
      await widget.state.deleteHabit(habit);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) showXzToast(context, '删除失败：$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = XingzhiTokens.of(context);
    return Scaffold(
      backgroundColor: tokens.background,
      appBar: AppBar(
        title: Text(
          _isEditing
              ? '编辑${_type == HabitType.goal ? '目标' : '律己'}'
              : '新建${_type == HabitType.goal ? '目标' : '律己'}',
        ),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: '返回',
        ),
        actions: [
          if (_isEditing)
            IconButton(
              onPressed: _saving ? null : _delete,
              icon: Icon(Icons.delete_outline_rounded, color: tokens.danger),
              tooltip: '删除',
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            XzPicker<HabitType>(
              label: '类型',
              value: _type,
              options: const [
                XzPickerOption(value: HabitType.goal, label: '目标'),
                XzPickerOption(value: HabitType.quota, label: '律己'),
              ],
              onChanged: (value) => setState(() => _type = value),
            ),
            const SizedBox(height: 22),
            XzTextField(
              label: '名称',
              hint: _type == HabitType.goal ? '例如：阅读 30 分钟' : '例如：少刷短视频',
              controller: _nameController,
              errorText: _nameError,
            ),
            const SizedBox(height: 22),
            XzPicker<PeriodType>(
              label: '周期',
              value: _period,
              options: const [
                XzPickerOption(value: PeriodType.daily, label: '每天'),
                XzPickerOption(value: PeriodType.weekly, label: '每周'),
                XzPickerOption(value: PeriodType.monthly, label: '每月'),
                XzPickerOption(value: PeriodType.once, label: '一次性'),
              ],
              columns: 4,
              onChanged: (value) => setState(() => _period = value),
            ),
            const SizedBox(height: 22),
            Text(
              _type == HabitType.goal ? '目标次数' : '每周期额度',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            XzStepper(
              value: _target,
              min: 1,
              max: 999,
              onChanged: (value) => setState(() => _target = value),
            ),
            const SizedBox(height: 22),
            _HabitColorPicker(
              value: _colorToken,
              onChanged: (value) => setState(() => _colorToken = value),
            ),
            if (_type == HabitType.quota) ...[
              const SizedBox(height: 22),
              XzPicker<ThresholdMode>(
                label: '临界阈值',
                value: _thresholdMode,
                options: const [
                  XzPickerOption(value: ThresholdMode.auto, label: '自动（20%）'),
                  XzPickerOption(value: ThresholdMode.fixed, label: '固定'),
                ],
                columns: 2,
                onChanged: (value) => setState(() => _thresholdMode = value),
              ),
              if (_thresholdMode == ThresholdMode.fixed) ...[
                const SizedBox(height: 12),
                XzStepper(
                  value: _fixedThreshold.clamp(1, _target),
                  min: 1,
                  max: _target,
                  onChanged: (value) => setState(() => _fixedThreshold = value),
                  suffix: '次',
                ),
              ],
            ],
            const SizedBox(height: 22),
            _ReminderEditor(
              enabled: _remindersEnabled,
              minutes: _reminderMinutes,
              onToggle: _toggleReminders,
              onAdd: _addReminder,
              onRemove: (minute) => setState(() {
                _reminderMinutes.remove(minute);
                if (_reminderMinutes.isEmpty) _remindersEnabled = false;
              }),
            ),
            const SizedBox(height: 30),
            XzButton(
              label: _isEditing ? '保存修改' : '创建习惯',
              onPressed: _saving ? null : _save,
              loading: _saving,
            ),
          ],
        ),
      ),
    );
  }
}

class _HabitColorPicker extends StatelessWidget {
  const _HabitColorPicker({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = XingzhiTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('标识色', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final option in habitColorOptions)
              Semantics(
                button: true,
                selected: option.token == value,
                label: option.label,
                child: XzPressable(
                  onTap: () => onChanged(option.token),
                  borderRadius: BorderRadius.circular(20),
                  scale: .88,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: option.color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: option.token == value
                            ? tokens.primaryText
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: option.token == value
                        ? Icon(
                            Icons.check_rounded,
                            size: 20,
                            color: option.color.computeLuminance() > .65
                                ? const Color(0xFF000618)
                                : Colors.white,
                          )
                        : null,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _ReminderEditor extends StatelessWidget {
  const _ReminderEditor({
    required this.enabled,
    required this.minutes,
    required this.onToggle,
    required this.onAdd,
    required this.onRemove,
  });

  final bool enabled;
  final List<int> minutes;
  final ValueChanged<bool> onToggle;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    final tokens = XingzhiTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('提醒', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 2),
                  Text(
                    '可设置多个每日提醒时间',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: tokens.secondaryText),
                  ),
                ],
              ),
            ),
            XzSwitch(value: enabled, onChanged: onToggle, tooltip: '启用提醒'),
          ],
        ),
        if (minutes.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final minute in minutes)
                InputChip(
                  label: Text(reminderTimeLabel(minute)),
                  onDeleted: () => onRemove(minute),
                  deleteIcon: const Icon(Icons.close_rounded, size: 17),
                ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        TextButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add_rounded),
          label: Text(minutes.isEmpty ? '添加提醒时间' : '继续添加'),
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            foregroundColor: tokens.brand,
          ),
        ),
      ],
    );
  }
}
