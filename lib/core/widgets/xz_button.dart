import 'package:flutter/material.dart';

import '../theme/xingzhi_tokens.dart';
import 'xz_pressable.dart';

enum XzButtonStyle { primary, ghost, danger, plain }

class XzButton extends StatelessWidget {
  const XzButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.style = XzButtonStyle.primary,
    this.icon,
    this.loading = false,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final XzButtonStyle style;
  final IconData? icon;
  final bool loading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final tokens = XingzhiTokens.of(context);
    final enabled = onPressed != null && !loading;
    final foreground = switch (style) {
      XzButtonStyle.primary || XzButtonStyle.danger => Colors.white,
      XzButtonStyle.ghost => tokens.brand,
      XzButtonStyle.plain => tokens.primaryText,
    };
    final background = switch (style) {
      XzButtonStyle.primary => tokens.brand,
      XzButtonStyle.danger => tokens.danger,
      XzButtonStyle.ghost => Colors.transparent,
      XzButtonStyle.plain => tokens.surfaceMuted,
    };
    final border = switch (style) {
      XzButtonStyle.ghost => Border.all(color: tokens.brand),
      _ => Border.all(color: Colors.transparent),
    };

    final content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading)
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: foreground),
          )
        else if (icon != null)
          Icon(icon, size: 20, color: foreground),
        if (loading || icon != null) const SizedBox(width: 8),
        Flexible(
          child: Text(
            loading ? '保存中' : label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(color: foreground),
          ),
        ),
      ],
    );

    final button = XzPressable(
      onTap: enabled ? onPressed : null,
      borderRadius: BorderRadius.circular(12),
      scale: .98,
      child: AnimatedOpacity(
        opacity: enabled ? 1 : .56,
        duration: const Duration(milliseconds: 160),
        child: Material(
          color: enabled ? background : tokens.surfaceMuted,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: 48,
            constraints: BoxConstraints(minWidth: expand ? double.infinity : 0),
            padding: const EdgeInsets.symmetric(horizontal: 18),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: border,
            ),
            child: content,
          ),
        ),
      ),
    );

    if (!expand) return button;
    return SizedBox(width: double.infinity, child: button);
  }
}
