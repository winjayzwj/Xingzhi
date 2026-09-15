import 'package:flutter/material.dart';

import '../theme/xingzhi_tokens.dart';
import 'xz_pressable.dart';

class XzSwitch extends StatelessWidget {
  const XzSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.tooltip,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final tokens = XingzhiTokens.of(context);
    return Tooltip(
      message: tooltip ?? (value ? '开启' : '关闭'),
      child: Semantics(
        toggled: value,
        button: true,
        label: tooltip,
        child: XzPressable(
          onTap: () => onChanged(!value),
          borderRadius: BorderRadius.circular(99),
          scale: .94,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 50,
            height: 30,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: value ? tokens.brand : tokens.divider,
              borderRadius: BorderRadius.circular(99),
            ),
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: tokens.shadow,
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
