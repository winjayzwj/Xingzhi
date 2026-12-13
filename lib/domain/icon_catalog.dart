import 'models.dart';

// The IDs are stored in backups. Labels and grouping may change independently.
const _groups = <String, Map<String, String>>{
  '常用': {
    'goal': '养成',
    'quota': '克制',
    'date': '倒数日',
    'templates': '模板',
    'quick': '专注',
    'pomodoro': '番茄钟',
    'reading': '阅读',
    'walking': '散步',
    'stretch': '拉伸',
    'exercise': '运动',
    'monthly-review': '复盘',
    'takeout': '外卖',
    'milk-tea': '奶茶',
    'short-video': '短视频',
    'water': '喝水',
    'meditation': '冥想',
    'meal': '用餐',
    'sleep': '睡眠',
  },
  '运动': {
    'running': '跑步',
    'cycling': '骑行',
    'swimming': '游泳',
    'basketball': '篮球',
    'football': '足球',
    'tennis': '网球',
    'badminton': '羽毛球',
    'hiking': '登山',
    'jumprope': '跳绳',
    'boxing': '拳击',
  },
  '健康': {
    'toothbrush': '刷牙',
    'bath': '洗澡',
    'skincare': '护肤',
    'medicine': '服药',
    'heart': '心率',
    'scale': '体重',
    'eye': '护眼',
    'dental': '牙齿',
    'bandage': '康复',
    'breathing': '呼吸',
  },
  '饮食': {
    'apple': '水果',
    'milk': '牛奶',
    'coffee': '咖啡',
    'tea': '喝茶',
    'bread': '早餐',
    'salad': '蔬菜',
    'cake': '甜点',
    'egg': '鸡蛋',
    'cooking': '做饭',
    'burger': '快餐',
  },
  '学习': {
    'pencil': '写作',
    'study': '学习',
    'language': '外语',
    'exam': '考试',
    'math': '计算',
    'science': '科学',
    'idea': '灵感',
    'laptop': '编程',
    'work': '工作',
    'checklist': '计划',
  },
  '兴趣': {
    'music': '听歌',
    'piano': '钢琴',
    'guitar': '吉他',
    'paint': '绘画',
    'camera': '摄影',
    'movie': '电影',
    'game': '游戏',
    'puzzle': '拼图',
    'knitting': '手工',
    'chess': '下棋',
  },
  '生活': {
    'cleaning': '打扫',
    'laundry': '洗衣',
    'plants': '浇花',
    'flower': '鲜花',
    'shopping': '购物',
    'money': '存钱',
    'wallet': '记账',
    'pet': '宠物',
    'cat': '猫咪',
    'family': '家庭',
  },
  '心情': {
    'happy': '开心',
    'kindness': '关爱',
    'friends': '交流',
    'sun': '早起',
    'rain': '雨天',
    'rainbow': '彩虹',
    'star': '愿望',
    'panda': '熊猫',
    'hug': '拥抱',
    'leaf': '自然',
  },
  '纪念': {
    'birthday': '生日',
    'anniversary': '纪念日',
    'gift': '礼物',
    'holiday': '假期',
    'travel': '旅行',
    'flight': '航班',
    'rocket': '出发',
    'trophy': '成就',
    'alarm': '闹钟',
    'hourglass': '倒计时',
  },
};

final habitIcons = Map<String, String>.unmodifiable({
  for (final group in _groups.values) ...group,
});

final iconGroups = Map<String, List<String>>.unmodifiable({
  for (final group in _groups.entries)
    group.key: List<String>.unmodifiable(group.value.keys),
});

String? validIconId(Object? value) =>
    value is String && habitIcons.containsKey(value) ? value : null;

// Explicit aliases win over short labels such as “学习” in “学习钢琴”.
final _aliases = [
  (RegExp('奶茶'), 'milk-tea'),
  (RegExp('外卖'), 'takeout'),
  (RegExp('手机|视频'), 'short-video'),
  (RegExp('日记|复盘'), 'monthly-review'),
  (RegExp('跑步|慢跑|晨跑|夜跑'), 'running'),
  (RegExp('散步|走路|步行'), 'walking'),
  (RegExp('拉伸|瑜伽|yoga', caseSensitive: false), 'stretch'),
  (RegExp('健身|力量训练'), 'exercise'),
  (RegExp('喝水|饮水|补水|饮料'), 'water'),
  (RegExp('冥想|正念'), 'meditation'),
  (RegExp('睡|熬夜'), 'sleep'),
  (RegExp('弹琴|练琴|钢琴'), 'piano'),
  (RegExp('单车|自行车'), 'cycling'),
  (RegExp('英语|背词|单词'), 'language'),
  (RegExp('拍照'), 'camera'),
  (RegExp('做饭|下厨'), 'cooking'),
  (RegExp('吃药'), 'medicine'),
  (RegExp('早饭'), 'bread'),
  (RegExp('爬山'), 'hiking'),
];

String iconForName(String name, HabitType type) {
  for (final (pattern, id) in _aliases) {
    if (pattern.hasMatch(name)) return id;
  }
  for (final entry in habitIcons.entries) {
    if (name.contains(entry.value)) return entry.key;
  }
  if (name.contains(RegExp('饭|餐'))) return 'meal';
  if (name.contains(RegExp('读|书|学'))) return 'reading';
  if (name.contains('写')) return 'pencil';
  return type == HabitType.goal ? 'goal' : 'quota';
}

String iconForDate(String name) {
  for (final id in const [
    'birthday',
    'anniversary',
    'exam',
    'holiday',
    'travel',
    'flight',
    'family',
    'gift',
  ]) {
    if (name.contains(habitIcons[id]!)) return id;
  }
  return 'date';
}
