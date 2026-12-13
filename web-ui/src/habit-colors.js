export const habitColors = [
  ['sage', '鼠尾草', '#aad0bc'], ['sky', '薰衣草', '#b5a2d3'],
  ['wheat', '杏仁奶', '#ead5ac'], ['mist', '丁香雾', '#d4c6dc'],
  ['teal', '薄荷', '#8ebbad'], ['sun', '奶油黄', '#eec982'],
  ['orange', '蜜桃', '#dfa58e'], ['ice', '湖蓝', '#9fc7d5'],
];

export const legacyHabitColors = {blue: 'sky', gold: 'wheat', coral: 'orange', cyan: 'ice'};

export function habitColorHex(token, fallback = '#a6d3f2') {
  const key = legacyHabitColors[token] || token;
  return habitColors.find(([value]) => value === key)?.[2] ?? fallback;
}
