import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xingzhi/android/lunar_picker.dart';

void main() {
  testWidgets('选择春节并确认，禁选范围外的日期，翻月后可取消', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    DateTime? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showLunarDatePicker(
                  context: context,
                  initialDate: DateTime(2026, 2, 16, 10),
                  firstDate: DateTime(2026, 1, 31),
                  lastDate: DateTime(2026, 2, 17),
                );
              },
              child: const Text('打开'),
            ),
          ),
        ),
      ),
    );
    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(find.text('打开'));
    expect(find.text('休'), findsWidgets);
    expect(find.text('班'), findsWidgets);
    await tap(find.text('春节'));
    await tap(find.text('18'));
    await tap(find.byTooltip('下个月'));
    expect(find.textContaining('正月初一'), findsOneWidget);
    await tap(find.text('确定'));
    expect(result, DateTime(2026, 2, 17));

    await tap(find.text('打开'));
    await tap(find.byTooltip('上个月'));
    await tap(find.text('30'));
    expect(find.text('2026年2月16日'), findsOneWidget);
    await tap(find.text('31'));
    expect(find.text('2026年1月31日'), findsOneWidget);
    await tap(find.text('取消'));
    expect(result, isNull);
  });

  testWidgets('切换年份浏览未来节日不会打开未来打卡', (tester) async {
    final today = DateTime(2026, 12, 13);
    DateTime? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showLunarDatePicker(
                  context: context,
                  firstDate: today,
                  lastDate: today,
                  initialDate: today,
                  browse: true,
                );
              },
              child: const Text('月历'),
            ),
          ),
        ),
      ),
    );
    Future<void> tap(Finder f) async {
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await tap(find.text('月历'));
    expect(find.textContaining('国家公祭日'), findsOneWidget);
    expect(find.text('冬至'), findsOneWidget);
    await tap(find.byTooltip('下个月'));
    await tap(find.text('元旦'));
    expect(find.textContaining('仅查看'), findsOneWidget);
    expect(find.textContaining('元旦 · 休息'), findsOneWidget);
    await tap(find.text('2'));
    expect(find.textContaining('元旦假期'), findsOneWidget);
    await tap(find.text('31'));
    expect(find.textContaining('春节补班'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, '确定'))
          .onPressed,
      isNull,
    );
    await tap(find.text('今天'));
    await tap(find.text('确定'));
    expect(result, today);
  });

  testWidgets('统计跨月选区保留节日和正确的起止日', (tester) async {
    DateTimeRange? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showDialog<DateTimeRange>(
                  context: context,
                  builder: (_) => LunarDatePickerDialog(
                    initial: DateTime(2026, 9, 25),
                    rangeStart: DateTime(2026, 9, 20),
                    first: DateTime(2026, 9),
                    last: DateTime(2026, 10, 30),
                    title: '统计',
                  ),
                );
              },
              child: const Text('时段'),
            ),
          ),
        ),
      ),
    );
    Future<void> tap(Finder f) async {
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await tap(find.text('时段'));
    await tap(find.text('中秋节'));
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, '确定'))
          .onPressed,
      isNull,
    );
    await tap(find.byTooltip('下个月'));
    await tap(find.text('国庆节'));
    await tap(find.text('确定'));
    expect(
      result,
      DateTimeRange(start: DateTime(2026, 9, 25), end: DateTime(2026, 10, 1)),
    );
  });
}
