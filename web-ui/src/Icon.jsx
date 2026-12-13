import React from 'react';

const paths = {
  goal:'M12 3a9 9 0 1 0 9 9 M12 7a5 5 0 1 0 5 5 M12 12l8-8 M16 4h4v4',
  quota:'M12 3l8 3v6c0 4.2-3.7 7.2-8 9-4.3-1.8-8-4.8-8-9V6z M9 12l2 2 4-4',
  day:'M6 4.5h12a3 3 0 0 1 3 3v10.7a3 3 0 0 1-3 3H6a3 3 0 0 1-3-3V7.5a3 3 0 0 1 3-3z M7.5 2.5v4 M16.5 2.5v4 M3 9.5h18 M9 15l2 2 4-4',
  stopwatch:'M20 13.5a8 8 0 1 1-16 0 8 8 0 0 1 16 0 M10 2h4 M12 2v3 M18 8l2-2 M12 13.5l3-3',
  stats:'M3.5 18.5v-6a1.5 1.5 0 0 1 3 0v6a1.5 1.5 0 0 1-3 0 M10.5 18.5v-13a1.5 1.5 0 0 1 3 0v13a1.5 1.5 0 0 1-3 0 M17.5 18.5v-9a1.5 1.5 0 0 1 3 0v9a1.5 1.5 0 0 1-3 0',
  user:'M16 8a4 4 0 1 1-8 0a4 4 0 1 1 8 0 M4.5 21v-2a7.5 6 0 0 1 15 0v2',
  plus:'M12 5v14 M5 12h14', check:'m5 12 4.5 4.5L19 7', minus:'M5 12h14',
  book:'M12 6c-3-2-6-2-9-1v14c3-1 6-1 9 1 3-2 6-2 9-1V5c-3-1-6-1-9 1z M12 6v14',
  walk:'M13.8 5a1.7 1.7 0 1 0 0-3.4a1.7 1.7 0 1 0 0 3.4 M6 12l3-4 4-1 3 5 3 1 M13 8l-2 7-5 6 M11 15l4 2 2 5',
  water:'M12 2C10 6 5 11 5 15a7 7 0 0 0 14 0c0-4-5-9-7-13z M9 16c.2 1.4 1.4 2.3 3 2.5',
  journal:'M6 3h12a1 1 0 0 1 1 1v16a1 1 0 0 1-1 1H6z M9 3v18 M12 8h4 M12 11h3',
  food:'M5 3v6c0 3 5 3 5 0V3 M7.5 3v18 M19 21V3c-3 1-4 5-4 10h4',
  phone:'M7 2.5h10a1.5 1.5 0 0 1 1.5 1.5v16a1.5 1.5 0 0 1-1.5 1.5H7a1.5 1.5 0 0 1-1.5-1.5V4A1.5 1.5 0 0 1 7 2.5z M11 18h2',
  sun:'M16 12a4 4 0 1 1-8 0a4 4 0 1 1 8 0 M12 2v2 M12 20v2 M2 12h2 M20 12h2 M5 5l1.5 1.5 M17.5 17.5L19 19 M5 19l1.5-1.5 M17.5 6.5L19 5',
  moon:'M20 15a8.5 8.5 0 0 1-11-11A9 9 0 1 0 20 15z',
  calendar:'M4 6h16v14H4z M8 3v5 M16 3v5 M4 11h16',
  trend:'M3 17l6-7 4 3 7-8 M15 5h5v5',
  arrow:'M5 12h14 m-5-5 5 5-5 5', right:'m9 5 7 7-7 7',
  clock:'M21 12a9 9 0 1 1-18 0a9 9 0 1 1 18 0 M12 7v5l3 2',
  bell:'M5 16c2-2 2-4 2-7a5 5 0 0 1 10 0c0 3 0 5 2 7z M10 20h4',
  leaf:'M4 18C3 9 10 4 21 3c-1 10-6 16-14 14 M4 21l12-12',
  dots:'M4.8 12h.4 M11.8 12h.4 M18.8 12h.4', undo:'M4 10l4-4 M4 10l4 4 M4 10h9a6 6 0 0 1 6 6',
  manage:'M3 7h7m4 0h7 M3 17h11m4 0h3 M10 5v4 M15 15v4',
  route:'M3 18l6-10 3 5 3-8 6 13H3z'
};
export function Icon({name, size=20, ...rest}) {
  return <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.65" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true" {...rest}><path d={paths[name] || paths.leaf}/></svg>;
}
export function Brand() {
  return <div className="brand">
    <span className="brand-emblem" aria-hidden="true"/>
    <span>行止</span>
  </div>;
}
export const habitIcon = habit => {
  if (/阅读|读书/.test(habit.name)) return 'book';
  if (/走|步|运动|跑/.test(habit.name)) return 'walk';
  if (/水|饮/.test(habit.name)) return 'water';
  if (/记|写/.test(habit.name)) return 'journal';
  if (/吃|卖|餐/.test(habit.name)) return 'food';
  if (/视频|手机|屏幕/.test(habit.name)) return 'phone';
  return habit.type === 'goal' ? 'leaf' : 'quota';
};
