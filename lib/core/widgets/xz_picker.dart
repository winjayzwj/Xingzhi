import 'package:flutter/material.dart';

import '../theme/xingzhi_tokens.dart';
import 'xz_pressable.dart';

class XzPickerOption<T> {
  const XzPickerOption({required this.value, required this.label});

  final T value;
  final String label;
}

class XzPicker<T> extends StatelessWidget {
  const XzPicker({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.columns,
  });

  final String label;
  final T value;
  final List<XzPickerOption<T>> options;
  final ValueChanged<T> onChanged;
  final int? columns;

  @override
  Widget build(BuildContext context) {
    final tokens = XingzhiTokens.of(context);
    final gridColumns = columns ?? options.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final itemWidth =
                (constraints.maxWidth - (gridColumns - 1) * 8) / gridColumns;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final option in options)
                  SizedBox(
                    width: itemWidth,
                    child: XzPressable(
                      onTap: () => onChanged(option.value),
                      borderRadius: BorderRadius.circular(12),
                      scale: .97,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOutCubic,
                        height: 42,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: option.value == value
                              ? tokens.brand
                              : tokens.surfaceMuted,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: option.value == value
                              ? [
                                  BoxShadow(
                                    color: tokens.brand.withValues(alpha: .18),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ]
                              : null,
                        ),
                        child: Text(
                          option.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                color: option.value == value
                                    ? Colors.white
                                    : tokens.primaryText,
                              ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
