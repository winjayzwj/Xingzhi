import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../core/theme/xingzhi_tokens.dart';
import '../../core/widgets/xz_navigation.dart';
import '../../core/widgets/xz_pressable.dart';
import '../../domain/models.dart';
import '../../domain/stats_rules.dart';

class StatsPage extends StatefulWidget {
  const StatsPage({super.key, required this.state});

  final AppState state;

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  int _windowDays = 7;

  @override
  Widget build(BuildContext context) {
    final stats = computeStats(
      habits: widget.state.habits,
      events: widget.state.events,
      localNow: DateTime.now(),
      windowDays: _windowDays,
    );
    final trend = dailyRecordTrend(
      widget.state.events,
      DateTime.now(),
      days: 7,
    );
    final streak = currentGoalStreak(
      habits: widget.state.habits,
      events: widget.state.events,
      localNow: DateTime.now(),
    );
    final tokens = XingzhiTokens.of(context);
    return XzScaffold(
      selectedTab: AppTab.stats,
      onTabSelected: widget.state.selectTab,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 104),
        children: [
          Text('统计', style: Theme.of(context).textTheme.headlineLarge),
          const SizedBox(height: 4),
          Text(
            '只统计已经结束的周期',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: tokens.secondaryText),
          ),
          const SizedBox(height: 22),
          _WindowPicker(
            value: _windowDays,
            onChanged: (value) => setState(() => _windowDays = value),
          ),
          const SizedBox(height: 18),
          _StreakCard(streak: streak, trend: trend),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  label: '目标完成率',
                  value: _rate(stats.goalRatePercent),
                  detail: '${stats.goalMetCycles}/${stats.goalEndedCycles} 周期',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricCard(
                  label: '律己守住率',
                  value: _rate(stats.quotaRatePercent),
                  detail:
                      '${stats.quotaHeldCycles}/${stats.quotaEndedCycles} 周期',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  label: '总记录次数',
                  value: '${stats.totalRecords}',
                  detail: '窗口内流水',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricCard(
                  label: '一次性完成',
                  value: '${stats.oneTimeGoalCompletedCount}',
                  detail: '窗口内目标',
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          Text('逐习惯摘要', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          if (stats.summaries.isEmpty)
            _EmptyStats(tokens: tokens)
          else
            for (final summary in stats.summaries)
              _SummaryTile(summary: summary),
        ],
      ),
    );
  }
}

class _StreakCard extends StatelessWidget {
  const _StreakCard({required this.streak, required this.trend});

  final int streak;
  final List<int> trend;

  @override
  Widget build(BuildContext context) {
    final tokens = XingzhiTokens.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        color: tokens.brandSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('连续完成', style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 4),
                TweenAnimationBuilder<int>(
                  key: ValueKey(streak),
                  tween: IntTween(begin: 0, end: streak),
                  duration: const Duration(milliseconds: 420),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, child) => Text(
                    '$value 天',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
                Text(
                  '近 7 天记录趋势',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: tokens.secondaryText),
                ),
              ],
            ),
          ),
          TweenAnimationBuilder<double>(
            key: ValueKey(trend.join(',')),
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 460),
            curve: Curves.easeOutCubic,
            builder: (context, reveal, child) => SizedBox(
              width: 148,
              height: 54,
              child: CustomPaint(
                painter: _TrendPainter(
                  values: trend,
                  color: tokens.brand,
                  reveal: reveal,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter({
    required this.values,
    required this.color,
    required this.reveal,
  });

  final List<int> values;
  final Color color;
  final double reveal;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final maxValue = values.fold<int>(
      1,
      (max, value) => value > max ? value : max,
    );
    final path = Path();
    for (var index = 0; index < values.length; index++) {
      final x = values.length == 1
          ? size.width / 2
          : index * size.width / (values.length - 1);
      final y =
          size.height - (values[index] / maxValue) * (size.height - 8) - 4;
      if (index == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final area = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width * reveal, size.height));
    canvas.drawPath(area, Paint()..color = color.withValues(alpha: .13));
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    for (var index = 0; index < values.length; index++) {
      final x = values.length == 1
          ? size.width / 2
          : index * size.width / (values.length - 1);
      final y =
          size.height - (values[index] / maxValue) * (size.height - 8) - 4;
      canvas.drawCircle(Offset(x, y), 3, Paint()..color = color);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TrendPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.color != color ||
      oldDelegate.reveal != reveal;
}

String _rate(int? value) => value == null ? '--' : '$value%';

class _WindowPicker extends StatelessWidget {
  const _WindowPicker({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = XingzhiTokens.of(context);
    return Container(
      height: 42,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: tokens.surfaceMuted,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          for (final option in [7, 30])
            Expanded(
              child: XzPressable(
                onTap: () => onChanged(option),
                borderRadius: BorderRadius.circular(10),
                scale: .97,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: value == option
                        ? tokens.surface
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: value == option
                        ? [
                            BoxShadow(
                              color: tokens.shadow,
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    '$option 天',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.detail,
  });

  final String label;
  final String value;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final tokens = XingzhiTokens.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 13),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tokens.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: tokens.secondaryText),
          ),
          const SizedBox(height: 8),
          Text(value, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 2),
          Text(
            detail,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: tokens.secondaryText),
          ),
        ],
      ),
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({required this.summary});

  final HabitStatSummary summary;

  @override
  Widget build(BuildContext context) {
    final tokens = XingzhiTokens.of(context);
    final habit = summary.habit;
    final isOnce = habit.period == PeriodType.once;
    final progress = isOnce
        ? (summary.oneTimeCompletedCount > 0 ? '已完成' : '未完成')
        : '${summary.metCycleCount}/${summary.endedCycleCount} 周期';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: tokens.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  habit.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 3),
                Text(
                  '$progress · ${summary.recordCount} 次记录',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: tokens.secondaryText),
                ),
              ],
            ),
          ),
          Icon(
            habit.type == HabitType.goal
                ? Icons.check_circle_outline_rounded
                : Icons.remove_circle_outline_rounded,
            color: tokens.secondaryText,
            size: 22,
          ),
        ],
      ),
    );
  }
}

class _EmptyStats extends StatelessWidget {
  const _EmptyStats({required this.tokens});

  final XingzhiTokens tokens;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28),
    child: Text(
      '创建习惯并记录几次后，这里会出现你的统计。',
      style: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: tokens.secondaryText),
    ),
  );
}
