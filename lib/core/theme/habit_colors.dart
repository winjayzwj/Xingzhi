import 'package:flutter/material.dart';

@immutable
class HabitColorOption {
  const HabitColorOption({
    required this.token,
    required this.label,
    required this.value,
  });

  final String token;
  final String label;
  final int value;

  Color get color => Color(value);
}

const habitColorOptions = <HabitColorOption>[
  HabitColorOption(token: 'sage', label: '青灰', value: 0xFFAFC3A8),
  HabitColorOption(token: 'sky', label: '晴蓝', value: 0xFFA6D3F2),
  HabitColorOption(token: 'wheat', label: '麦黄', value: 0xFFF7D78C),
  HabitColorOption(token: 'mist', label: '雾蓝', value: 0xFFE7EEFB),
  HabitColorOption(token: 'teal', label: '湖蓝', value: 0xFF2B98BA),
  HabitColorOption(token: 'sun', label: '日光', value: 0xFFFFD46A),
  HabitColorOption(token: 'orange', label: '暖橙', value: 0xFFF8763F),
  HabitColorOption(token: 'ice', label: '冰蓝', value: 0xFF97D4E7),
];

HabitColorOption habitColorOptionFor(String token) {
  final compatibleToken = switch (token) {
    'blue' => 'sky',
    'gold' => 'wheat',
    'coral' => 'orange',
    'cyan' => 'ice',
    _ => token,
  };
  return habitColorOptions.firstWhere(
    (item) => item.token == compatibleToken,
    orElse: () => habitColorOptions[1],
  );
}

Color habitColorForToken(String token) => habitColorOptionFor(token).color;
