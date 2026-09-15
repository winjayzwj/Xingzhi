import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../core/theme/xingzhi_tokens.dart';
import '../../core/widgets/habit_card.dart';
import '../../core/widgets/xz_navigation.dart';
import '../../core/widgets/xz_toast.dart';
import '../../domain/habit_rules.dart';
import '../../domain/models.dart';
import '../habit/habit_editor_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.state});

  final AppState state;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _expanded = <PeriodType, bool>{
    PeriodType.daily: true,
    PeriodType.weekly: true,
    PeriodType.monthly: true,
    PeriodType.once: true,
  };

  Future<void> _create() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => HabitEditorPage(state: widget.state)),
    );
  }

  Future<void> _edit(Habit habit) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => HabitEditorPage(state: widget.state, habit: habit),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final goalHabits = widget.state.habits
        .where((habit) => habit.type == HabitType.goal)
        .toList();
    final completed = <Habit>[];
    final groups = <PeriodType, List<Habit>>{
      PeriodType.daily: [],
      PeriodType.weekly: [],
      PeriodType.monthly: [],
      PeriodType.once: [],
    };
    for (final habit in goalHabits) {
      final cycle = currentStateFor(habit, widget.state.events, DateTime.now());
      if (cycle.completed) {
        completed.add(habit);
      } else {
        groups[habit.period]!.add(habit);
      }
    }
    final pending = goalHabits.length - completed.length;
    final date = DateTime.now();
    return XzScaffold(
      selectedTab: AppTab.home,
      onTabSelected: widget.state.selectTab,
      floatingActionButton: XzFab(onPressed: _create),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 104),
        children: [
          _Header(
            title: '目标',
            subtitle:
                '${date.month}月${date.day}日 ${_weekday(date.weekday)} · 今天 $pending 项待完成',
            onMenu: () => showXzToast(context, '已是最新状态'),
          ),
          if (goalHabits.isEmpty)
            const _EmptyGoals()
          else ...[
            for (final period in [
              PeriodType.daily,
              PeriodType.weekly,
              PeriodType.monthly,
              PeriodType.once,
            ])
              if (groups[period]!.isNotEmpty)
                _GroupSection(
                  title: periodLabel(period),
                  countLabel: '${groups[period]!.length}项',
                  expanded: _expanded[period]!,
                  onToggle: () =>
                      setState(() => _expanded[period] = !_expanded[period]!),
                  children: groups[period]!
                      .map((habit) => _habitCard(habit))
                      .toList(),
                ),
            if (completed.isNotEmpty)
              _GroupSection(
                title: '已完成',
                countLabel: '${completed.length}项',
                expanded: true,
                onToggle: () {},
                completed: true,
                children: completed
                    .map((habit) => _habitCard(habit, compact: true))
                    .toList(),
              ),
          ],
        ],
      ),
    );
  }

  Widget _habitCard(Habit habit, {bool compact = false}) {
    final state = currentStateFor(habit, widget.state.events, DateTime.now());
    return HabitCard(
      state: state,
      compact: compact,
      onRecord: () async {
        if (state.completed) {
          final undone = await widget.state.undo(habit);
          if (mounted && undone) showXzToast(context, '已撤销完成');
          return;
        }
        final recorded = await widget.state.record(habit);
        if (!recorded && mounted) showXzToast(context, '这个目标本周期已完成');
      },
      onLongPress: () async {
        final undone = await widget.state.undo(habit);
        if (mounted) showXzToast(context, undone ? '已撤销最后一次记录' : '当前周期没有可撤销记录');
      },
      onTap: state.completed ? null : () => _edit(habit),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.subtitle,
    required this.onMenu,
  });

  final String title;
  final String subtitle;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final tokens = XingzhiTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.headlineLarge),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: tokens.secondaryText),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onMenu,
            icon: const Icon(Icons.more_vert_rounded),
            tooltip: '更多',
          ),
        ],
      ),
    );
  }
}

class _GroupSection extends StatelessWidget {
  const _GroupSection({
    required this.title,
    required this.countLabel,
    required this.expanded,
    required this.onToggle,
    required this.children,
    this.completed = false,
  });

  final String title;
  final String countLabel;
  final bool expanded;
  final VoidCallback onToggle;
  final List<Widget> children;
  final bool completed;

  @override
  Widget build(BuildContext context) {
    final tokens = XingzhiTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: onToggle,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                AnimatedRotation(
                  turns: expanded ? 0 : -.25,
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  child: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: tokens.secondaryText,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 5),
                Text(title, style: Theme.of(context).textTheme.titleSmall),
                const Spacer(),
                Text(
                  countLabel,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: completed ? tokens.brand : tokens.secondaryText,
                  ),
                ),
              ],
            ),
          ),
        ),
        ClipRect(
          child: AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: expanded ? Column(children: children) : const SizedBox(),
          ),
        ),
        const SizedBox(height: 5),
      ],
    );
  }
}

class _EmptyGoals extends StatelessWidget {
  const _EmptyGoals();

  @override
  Widget build(BuildContext context) {
    final tokens = XingzhiTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 120),
      child: Column(
        children: [
          Icon(
            Icons.check_circle_outline_rounded,
            size: 50,
            color: tokens.secondaryText,
          ),
          const SizedBox(height: 14),
          Text('还没有目标', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 5),
          Text(
            '从一个想坚持的小行动开始吧',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: tokens.secondaryText),
          ),
        ],
      ),
    );
  }
}

String _weekday(int value) =>
    const ['周一', '周二', '周三', '周四', '周五', '周六', '周日'][value - 1];
