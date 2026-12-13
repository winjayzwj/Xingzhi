import 'package:lunar/lunar.dart';

typedef LunarLabel = ({String short, String full, bool holiday, String mark});

// Keep the surrounding months warm across page transitions and selection changes.
final _labels = <int, LunarLabel>{};

String _name(String name) => name == '元旦节' ? '元旦' : name;

LunarLabel lunarDay(DateTime date) {
  final key = date.year * 10000 + date.month * 100 + date.day;
  if (_labels.length >= 128 && !_labels.containsKey(key)) {
    _labels.remove(_labels.keys.first);
  }
  return _labels.putIfAbsent(key, () => _label(date));
}

LunarLabel _label(DateTime date) {
  if (date.year < 1900 || date.year > 2100) {
    return (short: '', full: '', holiday: false, mark: '');
  }

  final lunar = Lunar.fromDate(date);
  final month = '${lunar.getMonthInChinese()}月';
  final day = lunar.getDayInChinese();
  final term = lunar.getJieQi();
  // Leap months have negative numbers. They do not repeat the festival.
  final traditional = const {
    (3, 3): '上巳节',
    (7, 15): '中元节',
    (10, 1): '寒衣节',
    (10, 15): '下元节',
    (12, 23): '北小年',
    (12, 24): '南小年',
  }[(lunar.getMonth(), lunar.getDay())];
  final festivals = <String>{
    ...lunar.getFestivals(),
    ?traditional,
    if (term == '清明') '清明节',
    for (final name in lunar.getSolar().getFestivals())
      if (name.length <= 3) _name(name),
    if (date.year >= 2014 && date.month == 12 && date.day == 13) '国家公祭日',
  };
  final labels = [...festivals, if (term.isNotEmpty && term != '清明') term];
  final short = labels.firstOrNull ?? (lunar.getDay() == 1 ? month : day);
  final schedule = HolidayUtil.getHolidayByYmd(date.year, date.month, date.day);
  var mark = '';
  if (schedule != null) {
    final name = _name(schedule.getName());
    final work = schedule.isWork();
    final named =
        festivals.contains(name) ||
        (name == '春节' && festivals.contains('除夕')) ||
        (name == '国庆中秋' && festivals.contains('中秋节'));
    mark = work ? '班' : '休';
    if (work) {
      labels.add('$name补班');
    } else {
      labels.add(named ? '休息' : '$name假期');
    }
  }
  return (
    short: short == '国家公祭日' ? '公祭日' : short,
    full: ['$month$day', ...labels].join(' · '),
    holiday: festivals.isNotEmpty,
    mark: mark,
  );
}
