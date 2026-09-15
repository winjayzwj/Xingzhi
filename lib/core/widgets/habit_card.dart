import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/habit_rules.dart';
import '../../domain/models.dart';
import '../theme/habit_colors.dart';
import '../theme/xingzhi_tokens.dart';
import 'progress_ring.dart';
import 'xz_pressable.dart';

class HabitCard extends StatelessWidget {
  const HabitCard({
    super.key,
    required this.state,
    required this.onRecord,
    this.onLongPress,
    this.onTap,
    this.compact = false,
  });

  final HabitCycleState state;
  final VoidCallback onRecord;
  final VoidCallback? onLongPress;
  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final tokens = XingzhiTokens.of(context);
    final isQuota = state.habit.type == HabitType.quota;
    final quotaStatus = isQuota ? state.quotaStatus : null;
    final completedGoal = !isQuota && state.completed;
    final exhaustedQuota =
        isQuota &&
        (quotaStatus == QuotaStatus.zero || quotaStatus == QuotaStatus.over);
    final visuallyDisabled = completedGoal || exhaustedQuota;
    final criticalQuota = isQuota && quotaStatus == QuotaStatus.critical;
    final identifierColor = habitColorForToken(state.habit.colorToken);
    final accent = visuallyDisabled ? tokens.secondaryText : identifierColor;
    final textColor = visuallyDisabled
        ? tokens.secondaryText
        : tokens.primaryText;
    final subtitle = isQuota
        ? '${quotaStatusLabel(quotaStatus!)} · ${periodLabel(state.habit.period)}'
        : '${state.count >= state.target ? '已完成' : '${state.count} / ${state.target}'} · ${periodLabel(state.habit.period)}';

    return Semantics(
      button: true,
      label: '${state.habit.name}，$subtitle',
      child: XzPressable(
        onLongPress: onLongPress,
        onTap: completedGoal ? null : onTap,
        borderRadius: BorderRadius.circular(16),
        scale: .985,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.only(bottom: 10),
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 12 : 14,
            vertical: compact ? 11 : 13,
          ),
          decoration: BoxDecoration(
            color: visuallyDisabled ? tokens.surfaceMuted : identifierColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: criticalQuota ? tokens.danger : Colors.transparent,
              width: criticalQuota ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              if (!isQuota)
                _GoalMark(done: state.completed, color: accent)
              else
                _QuotaDot(color: accent),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      state.habit.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(color: textColor),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: tokens.secondaryText),
                    ),
                  ],
                ),
              ),
              if (isQuota) ...[
                _QuotaBalance(
                  remaining: state.remaining,
                  target: state.target,
                  quotaStatus: quotaStatus!,
                  accent: accent,
                  trackColor: tokens.divider,
                  compact: compact,
                ),
                const SizedBox(width: 10),
              ],
              _RecordButton(
                isQuota: isQuota,
                completedGoal: completedGoal,
                color: accent,
                onPressed: onRecord,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GoalMark extends StatelessWidget {
  const _GoalMark({required this.done, required this.color});

  final bool done;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? color : Colors.transparent,
        border: Border.all(
          color: done
              ? color
              : XingzhiTokens.of(context).secondaryText.withValues(alpha: .35),
          width: 2,
        ),
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 150),
        child: Icon(
          Icons.check_rounded,
          key: ValueKey(done),
          color: done ? Colors.white : XingzhiTokens.of(context).secondaryText,
          size: 16,
        ),
      ),
    );
  }
}

class _QuotaDot extends StatelessWidget {
  const _QuotaDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 10,
    height: 10,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

class _QuotaBalance extends StatelessWidget {
  const _QuotaBalance({
    required this.remaining,
    required this.target,
    required this.quotaStatus,
    required this.accent,
    required this.trackColor,
    required this.compact,
  });

  final int remaining;
  final int target;
  final QuotaStatus quotaStatus;
  final Color accent;
  final Color trackColor;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final disabled =
        quotaStatus == QuotaStatus.zero || quotaStatus == QuotaStatus.over;
    return Semantics(
      label: '剩余 $remaining 次',
      child: SizedBox(
        width: compact ? 42 : 48,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ProgressRing(
              progress: remaining <= 0 ? 1 : remaining / target,
              size: compact ? 32 : 36,
              strokeWidth: 2.5,
              trackColor: trackColor,
              progressColor: accent,
              child: Text(
                '$remaining',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: accent,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (!compact) ...[
              const SizedBox(height: 2),
              Text(
                disabled ? '已用尽' : '剩余',
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: XingzhiTokens.of(context).secondaryText),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RecordButton extends StatelessWidget {
  const _RecordButton({
    required this.isQuota,
    required this.completedGoal,
    required this.color,
    required this.onPressed,
  });

  final bool isQuota;
  final bool completedGoal;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: completedGoal ? '撤销完成' : (isQuota ? '记录一次律己' : '完成一次目标'),
      child: XzPressable(
        onTap: () {
          HapticFeedback.lightImpact();
          onPressed();
        },
        borderRadius: BorderRadius.circular(20),
        scale: .88,
        child: Material(
          color: color,
          shape: const CircleBorder(),
          child: SizedBox(
            width: 34,
            height: 34,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 150),
              child: Icon(
                completedGoal
                    ? Icons.undo_rounded
                    : isQuota
                    ? Icons.remove_rounded
                    : Icons.check_rounded,
                key: ValueKey('$isQuota-$completedGoal'),
                color: Colors.white,
                size: 21,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String periodLabel(PeriodType period) => switch (period) {
  PeriodType.daily => '每天',
  PeriodType.weekly => '每周',
  PeriodType.monthly => '每月',
  PeriodType.once => '一次性',
};

String quotaStatusLabel(QuotaStatus status) => switch (status) {
  QuotaStatus.sufficient => '额度充足',
  QuotaStatus.critical => '临界',
  QuotaStatus.zero => '已用尽',
  QuotaStatus.over => '已超额',
};
