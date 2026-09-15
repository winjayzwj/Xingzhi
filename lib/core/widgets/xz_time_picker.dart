import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../domain/reminder_rules.dart';
import '../theme/xingzhi_tokens.dart';

Future<int?> showXzTimePicker(
  BuildContext context, {
  required int initialMinuteOfDay,
}) {
  final tokens = XingzhiTokens.of(context);
  final safeInitialMinute = isValidMinuteOfDay(initialMinuteOfDay)
      ? initialMinuteOfDay
      : 9 * 60;
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    backgroundColor: tokens.surface,
    barrierColor: Colors.black.withValues(alpha: 0.42),
    clipBehavior: Clip.antiAlias,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) =>
        _TimePickerSheet(initialMinuteOfDay: safeInitialMinute),
  );
}

class _TimePickerSheet extends StatefulWidget {
  const _TimePickerSheet({required this.initialMinuteOfDay});

  final int initialMinuteOfDay;

  @override
  State<_TimePickerSheet> createState() => _TimePickerSheetState();
}

class _TimePickerSheetState extends State<_TimePickerSheet> {
  late bool _isPm;
  late int _hour;
  late int _minute;
  late final FixedExtentScrollController _periodController;
  late final FixedExtentScrollController _hourController;
  late final FixedExtentScrollController _minuteController;

  @override
  void initState() {
    super.initState();
    final value = splitMinuteOfDay(widget.initialMinuteOfDay);
    _isPm = value.isPm;
    _hour = value.hour;
    _minute = value.minute;
    _periodController = FixedExtentScrollController(initialItem: _isPm ? 1 : 0);
    _hourController = FixedExtentScrollController(initialItem: _hour - 1);
    _minuteController = FixedExtentScrollController(initialItem: _minute);
  }

  @override
  void dispose() {
    _periodController.dispose();
    _hourController.dispose();
    _minuteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = XingzhiTokens.of(context);
    final textStyle = Theme.of(context).textTheme.titleMedium
        ?.copyWith(color: tokens.primaryText, fontWeight: FontWeight.w500);
    return SafeArea(
      child: ColoredBox(
        color: tokens.surface,
        child: SizedBox(
          height: 356,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: Row(
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('取消'),
                    ),
                    Expanded(
                      child: Text(
                        '选择提醒时间',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(
                        context,
                        minuteOfDayFrom12Hour(
                          isPm: _isPm,
                          hour: _hour,
                          minute: _minute,
                        ),
                      ),
                      child: const Text('确定'),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 26),
                child: Divider(color: tokens.divider, height: 1),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        height: 46,
                        decoration: BoxDecoration(
                          color: tokens.brandSoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: _Wheel(
                              controller: _periodController,
                              itemCount: 2,
                              labelBuilder: (index) => index == 0 ? '上午' : '下午',
                              textStyle: textStyle,
                              onSelected: (index) => _isPm = index == 1,
                            ),
                          ),
                          Expanded(
                            child: _Wheel(
                              controller: _hourController,
                              itemCount: 12,
                              labelBuilder: (index) => '${index + 1} 时',
                              textStyle: textStyle,
                              onSelected: (index) => _hour = index + 1,
                            ),
                          ),
                          Expanded(
                            child: _Wheel(
                              controller: _minuteController,
                              itemCount: 60,
                              labelBuilder: (index) =>
                                  '${index.toString().padLeft(2, '0')} 分',
                              textStyle: textStyle,
                              onSelected: (index) => _minute = index,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Wheel extends StatelessWidget {
  const _Wheel({
    required this.controller,
    required this.itemCount,
    required this.labelBuilder,
    required this.textStyle,
    required this.onSelected,
  });

  final FixedExtentScrollController controller;
  final int itemCount;
  final String Function(int index) labelBuilder;
  final TextStyle? textStyle;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return CupertinoPicker.builder(
      scrollController: controller,
      itemExtent: 46,
      selectionOverlay: const SizedBox.shrink(),
      onSelectedItemChanged: onSelected,
      childCount: itemCount,
      itemBuilder: (context, index) =>
          Center(child: Text(labelBuilder(index), style: textStyle)),
    );
  }
}
