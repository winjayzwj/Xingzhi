import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../core/theme/xingzhi_tokens.dart';
import '../../core/widgets/habit_card.dart';
import '../../core/widgets/xz_navigation.dart';
import '../../core/widgets/xz_toast.dart';
import '../../domain/habit_rules.dart';
import '../../domain/models.dart';
import '../habit/habit_editor_page.dart';

class SelfDisciplinePage extends StatelessWidget {
  const SelfDisciplinePage({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final quotas = state.habits
        .where((habit) => habit.type == HabitType.quota)
        .toList();
    final counts = <QuotaStatus, int>{
      for (final status in QuotaStatus.values) status: 0,
    };
    for (final habit in quotas) {
      counts[currentStateFor(habit, state.events, DateTime.now()).quotaStatus] =
          counts[currentStateFor(
            habit,
            state.events,
            DateTime.now(),
          ).quotaStatus]! +
          1;
    }
    final summary =
        '${counts[QuotaStatus.sufficient]} 项正常 · ${counts[QuotaStatus.critical]} 项临界 · ${counts[QuotaStatus.over]} 项超额';
    return XzScaffold(
      selectedTab: AppTab.selfDiscipline,
      onTabSelected: state.selectTab,
      floatingActionButton: XzFab(
        onPressed: () => Navigator.push<void>(
          context,
          MaterialPageRoute(
            builder: (_) =>
                HabitEditorPage(state: state, initialType: HabitType.quota),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 104),
        children: [
          _PageHeader(
            title: '律己',
            subtitle: quotas.isEmpty ? '给自己留出恰到好处的余地' : summary,
          ),
          if (quotas.isEmpty)
            const _EmptyQuota()
          else
            for (final habit in quotas)
              HabitCard(
                state: currentStateFor(habit, state.events, DateTime.now()),
                onRecord: () async {
                  await state.record(habit);
                },
                onLongPress: () async {
                  final undone = await state.undo(habit);
                  if (context.mounted) {
                    showXzToast(context, undone ? '已撤销最后一次记录' : '当前周期没有可撤销记录');
                  }
                },
                onTap: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => HabitEditorPage(state: state, habit: habit),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _PageHeader extends StatelessWidget {
  const _PageHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<XingzhiTokens>()!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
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
    );
  }
}

class _EmptyQuota extends StatelessWidget {
  const _EmptyQuota();

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<XingzhiTokens>()!;
    return Padding(
      padding: const EdgeInsets.only(top: 120),
      child: Column(
        children: [
          Icon(
            Icons.remove_circle_outline_rounded,
            size: 50,
            color: tokens.secondaryText,
          ),
          const SizedBox(height: 14),
          Text('还没有律己事项', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 5),
          Text(
            '记录一次克制，也是在照顾自己',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: tokens.secondaryText),
          ),
        ],
      ),
    );
  }
}
