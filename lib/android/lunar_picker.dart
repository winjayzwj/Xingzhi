import 'package:flutter/material.dart';

import 'common.dart';
import 'lunar_dates.dart';

Future<DateTime?> showLunarDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  bool browse = false,
  String? helpText,
  String? cancelText,
  String? confirmText,
}) => showDialog<DateTime>(
  context: context,
  builder: (_) => LunarDatePickerDialog(
    initial: DateUtils.dateOnly(initialDate),
    first: DateUtils.dateOnly(firstDate),
    last: DateUtils.dateOnly(lastDate),
    title: helpText ?? '选择日期',
    browse: browse,
    cancel: cancelText ?? '取消',
    confirm: confirmText ?? '确定',
  ),
);

class LunarDatePickerDialog extends StatefulWidget {
  const LunarDatePickerDialog({
    super.key,
    required this.initial,
    required this.first,
    required this.last,
    required this.title,
    this.cancel = '取消',
    this.confirm = '确定',
    this.browse = false,
    this.rangeStart,
  });

  final DateTime initial, first, last;
  final String title, cancel, confirm;
  final bool browse;
  final DateTime? rangeStart;

  @override
  State<LunarDatePickerDialog> createState() => _LunarDatePickerDialogState();
}

class _LunarDatePickerDialogState extends State<LunarDatePickerDialog> {
  DateTime get first => widget.browse ? DateTime(1900) : widget.first;
  DateTime get last => widget.browse ? DateTime(2100, 12, 31) : widget.last;
  DateTime _bound(DateTime d) => d.isBefore(first)
      ? first
      : d.isAfter(last)
      ? last
      : d;

  late DateTime selected = _bound(widget.initial);
  late DateTime month = DateTime(selected.year, selected.month);

  late DateTime? start = widget.rangeStart;
  bool pickingEnd = false;

  void _select(DateTime day) {
    setState(() {
      if (start != null) {
        if (!pickingEnd || day.isBefore(start!)) {
          start = day;
          pickingEnd = true;
        } else {
          pickingEnd = false;
        }
      }
      selected = day;
    });
  }

  void _confirm() {
    if (start == null) {
      Navigator.pop(context, selected);
    } else {
      Navigator.pop(context, DateTimeRange(start: start!, end: selected));
    }
  }

  Future<void> _input() async {
    if (start == null) {
      final result = await showDatePicker(
        context: context,
        initialEntryMode: DatePickerEntryMode.inputOnly,
        initialDate: selected,
        firstDate: first,
        lastDate: last,
        helpText: widget.title,
      );
      if (!mounted || result == null) return;
      _select(result);
    } else {
      final range = await showDateRangePicker(
        context: context,
        initialEntryMode: DatePickerEntryMode.inputOnly,
        initialDateRange: DateTimeRange(start: start!, end: selected),
        firstDate: first,
        lastDate: last,
        helpText: widget.title,
      );
      if (!mounted || range == null) return;
      start = range.start;
      selected = range.end;
      pickingEnd = false;
    }
    _browse(selected.year, selected.month);
  }

  void _browse(int year, int number) {
    final d = _bound(DateTime(year, number));
    setState(() => month = DateTime(d.year, d.month));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final offset = month.weekday - 1;
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    final lunar = lunarDay(selected);
    final today = DateTime.now();
    final preview =
        selected.isBefore(widget.first) || selected.isAfter(widget.last);
    String shortDate(DateTime d) => '${d.year}/${d.month}/${d.day}';
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(10),
      constraints: const BoxConstraints(maxWidth: 400),
      child: Panel(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    Text(
                      preview
                          ? '仅查看 · 无法在这一天打卡'
                          : pickingEnd
                          ? '选择结束日期'
                          : widget.title,
                      style: text.labelLarge,
                    ),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        start == null
                            ? '${selected.year}年${selected.month}月${selected.day}日'
                            : '${shortDate(start!)} 至 ${pickingEnd ? "…" : shortDate(selected)}',
                        style: start == null
                            ? text.titleLarge
                            : text.titleMedium,
                        textAlign: TextAlign.center,
                      ),
                    ),
                    Text(
                      '农历 ${lunar.full}',
                      style: text.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                    _monthBar(),
                    Row(
                      children: [
                        for (final label in '一二三四五六日'.split(''))
                          Expanded(
                            child: Center(
                              child: Text(label, style: text.bodySmall),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    for (var start = 1 - offset; start <= days; start += 7)
                      Row(
                        children: [
                          for (var i = start; i < start + 7; i++)
                            Expanded(
                              child: i < 1 || i > days
                                  ? const SizedBox.shrink()
                                  : _cell(
                                      DateTime(month.year, month.month, i),
                                      today,
                                    ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              spacing: 8,
              children: [
                IconButton(
                  tooltip: '输入日期',
                  onPressed: _input,
                  icon: const Icon(Icons.edit_outlined, size: 20),
                ),
                if (widget.browse)
                  TextButton(
                    onPressed: () {
                      _select(widget.last);
                      _browse(widget.last.year, widget.last.month);
                    },
                    child: const Text('今天'),
                  ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(widget.cancel),
                ),
                FilledButton(
                  onPressed: preview || pickingEnd ? null : _confirm,
                  child: Text(widget.confirm),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _monthBar() {
    final year = month.year, number = month.month;
    final firstMonth = year == first.year ? first.month : 1;
    final lastMonth = year == last.year ? last.month : 12;
    return DropdownButtonHideUnderline(
      child: Row(
        children: [
          IconButton(
            tooltip: '上个月',
            onPressed: DateUtils.isSameMonth(month, first)
                ? null
                : () => _browse(year, number - 1),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            flex: 3,
            child: _jump(
              year,
              first.year,
              last.year,
              '年',
              (y) => _browse(y, number),
            ),
          ),
          Expanded(
            flex: 2,
            child: _jump(
              number,
              firstMonth,
              lastMonth,
              '月',
              (m) => _browse(year, m),
            ),
          ),
          IconButton(
            tooltip: '下个月',
            onPressed: DateUtils.isSameMonth(month, last)
                ? null
                : () => _browse(year, number + 1),
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }

  Widget _jump(
    int value,
    int first,
    int last,
    String suffix,
    ValueChanged<int> onChanged,
  ) {
    Widget label(int i) =>
        FittedBox(fit: BoxFit.scaleDown, child: Text('$i$suffix'));
    if (first == last) return Center(child: label(value));
    return DropdownButton<int>(
      isExpanded: true,
      value: value,
      items: [
        for (var i = first; i <= last; i++)
          DropdownMenuItem(value: i, child: label(i)),
      ],
      onChanged: (n) => onChanged(n!),
    );
  }

  Widget _cell(DateTime day, DateTime today) {
    final colors = Theme.of(context).colorScheme;
    final chosen = day == selected || day == start;
    final inRange =
        start != null && day.isAfter(start!) && day.isBefore(selected);
    final enabled = day == _bound(day);
    final current = DateUtils.isSameDay(day, today);
    final lunar = lunarDay(day);

    final accent = chosen ? colors.onPrimary : colors.primary;
    final radius = BorderRadius.circular(15);
    return Semantics(
      button: true,
      enabled: enabled,
      selected: chosen,
      label:
          '${current ? '今天，' : ''}${day.year}年${day.month}月${day.day}日，农历${lunar.full}',
      child: Opacity(
        opacity: enabled ? 1 : .38,
        child: Ink(
          decoration: BoxDecoration(
            color: chosen
                ? colors.primary
                : inRange
                ? colors.secondaryContainer
                : null,
            border: current && !chosen ? Border.all(color: accent) : null,
            borderRadius: radius,
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: enabled ? () => _select(day) : null,
            child: ExcludeSemantics(
              child: SizedBox(
                height: 48,
                child: lunarCellLabel(day, lunar, colors, chosen),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Widget lunarDayNumber(
  DateTime day,
  LunarLabel lunar,
  ColorScheme colors,
  bool chosen, {
  double size = 16,
}) {
  final rest = colors.brightness == Brightness.dark
      ? const Color(0xffffb4ac)
      : const Color(0xffa33b38);
  return Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 1,
    children: [
      Text(
        '${day.day}',
        style: TextStyle(
          fontSize: size,
          height: 1.2,
          color: chosen ? colors.onPrimary : colors.onSurface,
          fontWeight: FontWeight.w500,
        ),
      ),
      if (lunar.mark.isNotEmpty)
        Text(
          lunar.mark,
          style: TextStyle(
            fontSize: 11,
            height: 1.2,
            fontWeight: FontWeight.w500,
            color: chosen
                ? colors.onPrimary
                : lunar.mark == '休'
                ? rest
                : colors.primary,
          ),
        ),
    ],
  );
}

Widget lunarCellLabel(
  DateTime day,
  LunarLabel lunar,
  ColorScheme colors,
  bool chosen,
) {
  final accent = chosen ? colors.onPrimary : colors.primary;
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 2),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          lunarDayNumber(day, lunar, colors, chosen),
          Text(
            lunar.short,
            style: TextStyle(
              fontSize: 11,
              color: lunar.holiday || chosen ? accent : colors.onSurfaceVariant,
              fontWeight: lunar.holiday ? FontWeight.w500 : null,
            ),
          ),
        ],
      ),
    ),
  );
}
