import 'package:flutter_test/flutter_test.dart';
import 'package:xingzhi/android/lunar_dates.dart';

void main() {
  test('农历初一显示月名，闰月不重复过端午', () {
    expect(lunarDay(DateTime(2025, 7, 25)).short, '闰六月');
    expect(lunarDay(DateTime(2009, 6, 27)).full, '闰五月初五');
    expect(lunarDay(DateTime(2009, 6, 27)).holiday, isFalse);
  });

  test('除夕适配大小月，节日同日保留两个名称', () {
    expect(lunarDay(DateTime(2024, 2, 9)).short, '除夕');
    expect(lunarDay(DateTime(2026, 2, 16)).full, '腊月廿九 · 除夕 · 休息');
    expect(lunarDay(DateTime(2026, 2, 17, 23)).full, '正月初一 · 春节 · 休息');
    expect(lunarDay(DateTime(2020, 10, 1)).full, contains('中秋节 · 国庆节'));
  });

  test('清明随节气变化，节名优先于农历日', () {
    expect(lunarDay(DateTime(2025, 4, 4)).short, '清明节');
    expect(lunarDay(DateTime(2026, 4, 5)).short, '清明节');
    expect(lunarDay(DateTime(2026, 4, 4)).holiday, isFalse);
    expect(lunarDay(DateTime(2026, 6, 19)).short, '端午节');
    expect(lunarDay(DateTime(2026, 9, 25)).short, '中秋节');
    expect(lunarDay(DateTime(2026, 5, 1)).short, '劳动节');
  });

  test('区分节日、放假和补班，不推算未公布的调休', () {
    final rest = lunarDay(DateTime(2026, 2, 19));
    expect(rest, (short: '初三', full: '正月初三 · 春节假期', holiday: false, mark: '休'));
    expect(lunarDay(DateTime(2026, 2, 18)).full, '正月初二 · 雨水 · 春节假期');
    expect(lunarDay(DateTime(2026, 2, 14)).full, '腊月廿七 · 情人节 · 春节补班');
    expect(lunarDay(DateTime(2026, 10, 4)).full, contains('国庆节假期'));
    expect(lunarDay(DateTime(2026, 2, 28)).mark, '班');
    expect(lunarDay(DateTime(2027, 1, 31)).full, endsWith('补班'));
    expect(lunarDay(DateTime(2027, 2, 6)).mark, '休');
    expect(lunarDay(DateTime(2099, 1, 1)).mark, isEmpty);
    expect(lunarDay(DateTime(2099, 1, 1)).short, '元旦');
  });

  test('传统节日、公历节日、节气与纪念日不会自动标休', () {
    expect(lunarDay(DateTime(2026, 8, 27)).short, '中元节');
    expect(lunarDay(DateTime(2026, 5, 10)).short, '母亲节');
    expect(lunarDay(DateTime(2026, 6, 21)).full, contains('父亲节 · 夏至 · 端午节假期'));
    final winter = lunarDay(DateTime(2026, 12, 22));
    expect(winter.short, '冬至');
    expect(winter.holiday, isFalse);
    expect(winter.mark, isEmpty);
    final memorial = lunarDay(DateTime(2026, 12, 13));
    expect(memorial.short, '公祭日');
    expect(memorial.full, '冬月初五 · 国家公祭日');
    expect(memorial.mark, isEmpty);
    expect(lunarDay(DateTime(2026, 12, 25)).short, '圣诞节');
    expect(lunarDay(DateTime(2027, 1, 1)).full, endsWith('元旦 · 休息'));
  });

  test('支持公历 1900 至 2100，越界留空', () {
    expect(lunarDay(DateTime(1900, 1, 1)).full, isNotEmpty);
    expect(lunarDay(DateTime(2100, 12, 31)).full, isNotEmpty);
    expect(lunarDay(DateTime(2101, 1, 1)).short, isEmpty);
  });

  test('逐日校验 2026 和 2027 年国务院公布的放假与补班安排', () {
    // 月日按 MMDD 编码。
    const rest = {
      2026: [
        (101, 103),
        (215, 223),
        (404, 406),
        (501, 505),
        (619, 621),
        (925, 927),
        (1001, 1007),
      ],
      2027: [
        (101, 103),
        (205, 213),
        (403, 405),
        (501, 505),
        (609, 609),
        (915, 915),
        (1001, 1007),
      ],
    };
    const work = {
      2026: {104, 214, 228, 509, 920, 1010},
      2027: {131, 214, 508, 926, 1009},
    };
    for (final year in rest.keys) {
      for (
        var d = DateTime.utc(year);
        d.year == year;
        d = d.add(const Duration(days: 1))
      ) {
        final md = d.month * 100 + d.day;
        final holiday = rest[year]!.any(
          (span) => md >= span.$1 && md <= span.$2,
        );
        final expected = holiday
            ? '休'
            : work[year]!.contains(md)
            ? '班'
            : '';
        expect(lunarDay(d).mark, expected, reason: d.toIso8601String());
      }
    }
  });
}
