import 'models.dart';

class HabitTemplate {
  const HabitTemplate({
    required this.id,
    required this.name,
    required this.description,
    required this.type,
    required this.period,
    required this.target,
    this.weekdays = const [1, 2, 3, 4, 5, 6, 7],
  });

  final String id;
  final String name;
  final String description;
  final HabitType type;
  final PeriodType period;
  final int target;
  final List<int> weekdays;
}

const habitTemplates = <HabitTemplate>[
  HabitTemplate(
    id: 'reading',
    name: '阅读 10 分钟',
    description: '读满 10 分钟记 1 次。',
    type: HabitType.goal,
    period: PeriodType.daily,
    target: 1,
  ),
  HabitTemplate(
    id: 'walking',
    name: '散步 15 分钟',
    description: '散步 15 分钟后记 1 次。',
    type: HabitType.goal,
    period: PeriodType.daily,
    target: 1,
  ),
  HabitTemplate(
    id: 'stretch',
    name: '工作日拉伸',
    description: '周一至周五，拉伸一次记 1 次。',
    type: HabitType.goal,
    period: PeriodType.daily,
    target: 1,
    weekdays: [1, 2, 3, 4, 5],
  ),
  HabitTemplate(
    id: 'exercise',
    name: '运动',
    description: '一周安排 3 次，时间由你决定。',
    type: HabitType.goal,
    period: PeriodType.weekly,
    target: 3,
  ),
  HabitTemplate(
    id: 'monthly-review',
    name: '每月复盘',
    description: '整理本月收获，写下下月计划。',
    type: HabitType.goal,
    period: PeriodType.monthly,
    target: 1,
  ),
  HabitTemplate(
    id: 'takeout',
    name: '少点外卖',
    description: '每点一次外卖记 1 次。',
    type: HabitType.quota,
    period: PeriodType.weekly,
    target: 2,
  ),
  HabitTemplate(
    id: 'milk-tea',
    name: '少喝奶茶',
    description: '每喝一杯记 1 次。',
    type: HabitType.quota,
    period: PeriodType.weekly,
    target: 2,
  ),
  HabitTemplate(
    id: 'short-video',
    name: '少刷短视频',
    description: '每打开一次短视频记 1 次。',
    type: HabitType.quota,
    period: PeriodType.daily,
    target: 2,
  ),
];
