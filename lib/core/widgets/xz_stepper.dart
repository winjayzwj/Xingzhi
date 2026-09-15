import 'package:flutter/material.dart';

import '../theme/xingzhi_tokens.dart';

class XzStepper extends StatelessWidget {
  const XzStepper({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.suffix = '次',
  });

  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    final tokens = XingzhiTokens.of(context);
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: tokens.surfaceMuted,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StepButton(
            icon: Icons.remove_rounded,
            tooltip: '减少',
            color: value <= min ? tokens.secondaryText : tokens.brand,
            onTap: value <= min ? null : () => onChanged(value - 1),
          ),
          SizedBox(
            width: 58,
            child: Center(
              child: Text(
                '$value$suffix',
                style: Theme.of(context).textTheme.titleSmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          _StepButton(
            icon: Icons.add_rounded,
            tooltip: '增加',
            color: value >= max ? tokens.secondaryText : tokens.brand,
            onTap: value >= max ? null : () => onChanged(value + 1),
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      icon: Icon(icon, size: 22, color: color),
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
    );
  }
}
