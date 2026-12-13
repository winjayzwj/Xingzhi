import 'package:flutter/material.dart';

import '../app/app_state.dart';
import '../domain/habit_templates.dart';
import '../domain/models.dart';
import 'common.dart';
import 'habits.dart';
import 'planner.dart';

enum _Action { goal, quota, date, templates, quick, pomodoro, timer }

Future<void> showQuickAdd(BuildContext context, AppState state) async {
  final action = await _sheet<_Action>(
    context,
    '快捷新建',
    (sheet) => _actions(sheet, state),
  );
  if (action == null || !context.mounted) return;
  switch (action) {
    case _Action.goal:
      await editHabit(context, state);
    case _Action.quota:
      await editHabit(context, state, type: HabitType.quota);
    case _Action.date:
      await editDate(context, state);
    case _Action.templates:
      final template = await _sheet<HabitTemplate>(
        context,
        '习惯模板',
        (sheet) => Column(
          children: [
            for (final t in habitTemplates)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: templateMark(t),
                title: Text(t.name),
                subtitle: Text(t.description),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.pop(sheet, t),
              ),
          ],
        ),
      );
      if (template != null && context.mounted) {
        await editHabit(context, state, template: template);
      }
    case _Action.quick:
    case _Action.pomodoro:
      await quickFocus(context, state, pomodoro: action == _Action.pomodoro);
    case _Action.timer:
      await switchTab(context, state, AppTab.focus);
  }
}

Future<T?> _sheet<T>(
  BuildContext context,
  String title,
  WidgetBuilder body,
) async {
  Future<T?>? closed;
  final selection = await showModalBottomSheet<T>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 520),
    sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : const AnimationStyle(
            duration: Duration(milliseconds: 190),
            reverseDuration: Duration(milliseconds: 140),
          ),
    builder: (sheet) {
      closed = ModalRoute.of<T>(sheet)?.completed;
      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const SizedBox(width: 4),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        title,
                        style: Theme.of(sheet).textTheme.titleLarge,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '关闭',
                    onPressed: () => Navigator.pop(sheet),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              body(sheet),
            ],
          ),
        ),
      );
    },
  );
  // Navigator.pop returns the value before the sheet finishes sliding away.
  if (selection != null) await closed;
  return selection;
}

Widget _actions(BuildContext context, AppState state) {
  const items = [
    (_Action.goal, '养成习惯'),
    (_Action.quota, '克制习惯'),
    (_Action.date, '倒数日'),
    (_Action.templates, '习惯模板'),
  ];
  final text = Theme.of(context).textTheme;
  final colors = Theme.of(context).colorScheme;
  final size = MediaQuery.textScalerOf(context).scale(14);
  void choose(_Action action) => Navigator.pop(context, action);
  return LayoutBuilder(
    builder: (context, box) {
      final columns = box.maxWidth >= 4 * (size * 4 + 10) ? 4 : 2;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            children: [
              for (final (action, label) in items)
                SizedBox(
                  width: box.maxWidth / columns,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.onSurface,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    onPressed: () => choose(action),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 8,
                      children: [
                        actionArt(action.name, size: columns == 4 ? 46 : 42),
                        Text(label, textAlign: TextAlign.center),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const Divider(height: 24),
          ListenableBuilder(
            listenable: state,
            builder: (context, _) {
              final timer = state.planner['timer'];
              if (timer != null) {
                return FilledButton.tonalIcon(
                  onPressed: () => choose(_Action.timer),
                  icon: actionArt(
                    timer['mode'] == 'pomodoro' ? 'pomodoro' : 'quick',
                    size: 24,
                  ),
                  label: const Text('查看计时'),
                );
              }
              final width = box.maxWidth >= size * 20 + 8
                  ? (box.maxWidth - 8) / 2
                  : box.maxWidth;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Text('立即开始 · 仅计时', style: text.bodySmall),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final (action, label) in const [
                        (_Action.quick, '专注 5 分钟'),
                        (_Action.pomodoro, '番茄钟 25 分钟'),
                      ])
                        SizedBox(
                          width: width,
                          child: FilledButton.tonalIcon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              foregroundColor: action == _Action.pomodoro
                                  ? colors.onTertiaryContainer
                                  : colors.onSecondaryContainer,
                              backgroundColor: action == _Action.pomodoro
                                  ? colors.tertiaryContainer
                                  : colors.secondaryContainer,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            icon: actionArt(action.name, size: 24),
                            onPressed: () => choose(action),
                            label: Text(label),
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ],
      );
    },
  );
}
