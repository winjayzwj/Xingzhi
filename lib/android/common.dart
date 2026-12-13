import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../app/app_state.dart';
import '../core/theme/habit_colors.dart';
import '../domain/habit_templates.dart';
import '../domain/icon_catalog.dart';
import '../domain/models.dart';

extension PandaTones on PandaPalette {
  ({String label, Color background, Color accent}) tones(bool dark) {
    final (name, lightBg, lightAccent, darkBg, darkAccent) = switch (this) {
      PandaPalette.white => (
        dark ? '墨灰' : '纯白',
        0xffffffff,
        0xff34363d,
        0xff16171a,
        0xffeceef3,
      ),
      PandaPalette.sky => (
        '晴空',
        0xffebf5ff,
        0xff215fb6,
        0xff121e30,
        0xffa4ceff,
      ),
      PandaPalette.sunrise => (
        '晨曦',
        0xfff1eff9,
        0xff5953af,
        0xff201f32,
        0xffc4c0ff,
      ),
      PandaPalette.rose => (
        '樱粉',
        0xffffeff4,
        0xffab3861,
        0xff2b1922,
        0xffffb1ca,
      ),
      PandaPalette.apricot => (
        '杏橙',
        0xfffff1e3,
        0xffa54a16,
        0xff291d18,
        0xffffba8a,
      ),
    };
    return (
      label: name,
      background: Color(dark ? darkBg : lightBg),
      accent: Color(dark ? darkAccent : lightAccent),
    );
  }
}

// Animate the illustration with the Material theme without replacing the page.
class _Daybreak extends ThemeExtension<_Daybreak> {
  const _Daybreak(this.opacity);
  final double opacity;

  @override
  _Daybreak copyWith({double? opacity}) => _Daybreak(opacity ?? this.opacity);

  @override
  _Daybreak lerp(_Daybreak? other, double t) =>
      other == null ? this : _Daybreak(opacity + (other.opacity - opacity) * t);
}

ThemeData bambooTheme(
  Brightness brightness, [
  PandaPalette palette = PandaPalette.white,
]) {
  final dark = brightness == Brightness.dark;
  final (:background, :accent, label: _) = palette.tones(dark);
  final sunrise = palette == PandaPalette.sunrise;
  final surface = dark
      ? Color.lerp(background, Colors.white, .055)!
      : Colors.white;
  Color tint(double strength) => Color.lerp(surface, accent, strength)!;
  final scheme = ColorScheme.fromSeed(
    seedColor: accent,
    dynamicSchemeVariant: palette == PandaPalette.white
        ? DynamicSchemeVariant.monochrome
        : DynamicSchemeVariant.tonalSpot,
    brightness: brightness,
    primary: accent,
    onPrimary: dark ? background : Colors.white,
    primaryContainer: tint(dark ? .26 : .16),
    onPrimaryContainer: dark
        ? Colors.white
        : Color.lerp(accent, Colors.black, .25),
    secondary: accent,
    onSecondary: dark ? background : Colors.white,
    surface: surface,
    surfaceContainerLow: tint(dark ? .08 : .05),
    tertiary: dark ? const Color(0xffffc0a4) : const Color(0xff994420),
    tertiaryContainer: dark ? const Color(0xff573933) : const Color(0xffffe9d9),
    onTertiaryContainer: dark
        ? const Color(0xffffe6d7)
        : const Color(0xff813815),
    onSurface: dark ? const Color(0xfff7f7fa) : const Color(0xff28292f),
    onSurfaceVariant: dark ? const Color(0xffd0d0d9) : const Color(0xff5d606a),
    secondaryContainer: tint(dark ? .18 : .11),
    onSecondaryContainer: dark
        ? tint(.97)
        : Color.lerp(accent, Colors.black, .16),
  );
  final base = ThemeData(
    fontFamily: 'PandaRound',
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    extensions: [_Daybreak(sunrise ? 1 : 0)],
  );
  final type = base.textTheme.apply(
    bodyColor: scheme.onSurface,
    displayColor: scheme.onSurface,
  );
  return base.copyWith(
    textTheme: type.copyWith(
      headlineMedium: type.headlineMedium!.copyWith(
        fontSize: 26,
        fontWeight: FontWeight.w500,
      ),
      titleLarge: type.titleLarge!.copyWith(
        fontSize: 19,
        fontWeight: FontWeight.w500,
      ),
      titleMedium: type.titleMedium!.copyWith(
        fontSize: 17,
        fontWeight: FontWeight.w500,
      ),
      bodyLarge: type.bodyLarge!.copyWith(height: 1.38),
      bodySmall: type.bodySmall!.copyWith(
        fontSize: 13,
        color: scheme.onSurfaceVariant,
      ),
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant.withValues(alpha: .48),
      thickness: 1,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      scrolledUnderElevation: 0,
      centerTitle: true,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      selectedColor: scheme.secondaryContainer,
      side: BorderSide.none,
      shape: const StadiumBorder(),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 44),
        backgroundBuilder: (_, states, child) => DecoratedBox(
          decoration: ShapeDecoration(
            shape: const StadiumBorder(side: BorderSide(color: Colors.white30)),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                states.contains(WidgetState.pressed)
                    ? Colors.white24
                    : Colors.white12,
                Colors.transparent,
              ],
            ),
          ),
          child: child,
        ),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      dragHandleColor: scheme.onSurfaceVariant.withValues(alpha: .35),
      dragHandleSize: const Size(36, 4),
      showDragHandle: true,
    ),
    dialogTheme: DialogThemeData(backgroundColor: scheme.surface),
    popupMenuTheme: PopupMenuThemeData(
      color: scheme.surface.withValues(alpha: .97),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: scheme.primary),
      ),
    ),
  );
}

/// The same panda and pale blue background as the Android launcher.
class HabitLogo extends StatelessWidget {
  const HabitLogo({super.key, required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(size * .07),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * .29),
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xfff3f7ff), Color(0xffb4caf1)],
      ),
    ),
    child: Image.asset(
      'assets/android/panda.png',
      cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).ceil(),
      excludeFromSemantics: true,
    ),
  );
}

class CloudBackdrop extends StatelessWidget {
  const CloudBackdrop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final bg = theme.scaffoldBackgroundColor;
    final opacity = theme.extension<_Daybreak>()?.opacity ?? 0;
    final skyHeight =
        MediaQuery.sizeOf(context).width.clamp(336.0, 480.0) * .91;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (opacity > 0 && !MediaQuery.highContrastOf(context))
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: skyHeight,
            child: RepaintBoundary(
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0, .52, .79, 1],
                    colors: [
                      bg.withValues(alpha: 1 - opacity * (dark ? .12 : .35)),
                      bg.withValues(alpha: 1 - opacity * (dark ? .18 : .88)),
                      bg.withValues(alpha: 1 - opacity * (dark ? .19 : .76)),
                      bg,
                    ],
                  ),
                ),
                child: Image.asset(
                  'assets/android/sunrise.webp',
                  fit: BoxFit.fill,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
        BackdropGroup(child: child),
      ],
    );
  }
}

class GlassPress extends StatefulWidget {
  const GlassPress({super.key, required this.child});
  final Widget child;
  @override
  State<GlassPress> createState() => _GlassPressState();
}

class _GlassPressState extends State<GlassPress> {
  bool down = false;
  void release(PointerEvent _) {
    if (down) setState(() => down = false);
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return Listener(
      onPointerDown: (_) => setState(() => down = true),
      onPointerCancel: release,
      onPointerUp: release,
      child: AnimatedScale(
        scale: down ? .94 : 1,
        duration: Duration(milliseconds: down ? 85 : 270),
        curve: down ? Curves.easeOut : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final solid = MediaQuery.highContrastOf(context);
    final glass = !solid && (theme.extension<_Daybreak>()?.opacity ?? 0) > 0;
    final dark = colors.brightness == Brightness.dark;
    final radius = BorderRadius.circular(22);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: colors.onSurface.withValues(alpha: dark ? 0 : .06),
            blurRadius: 14,
            offset: Offset(0, 7),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter.grouped(
          enabled: glass,
          filter: ImageFilter.blur(sigmaX: 7, sigmaY: 7),
          child: Material(
            color: colors.surface.withValues(
              alpha: !glass
                  ? 1
                  : dark
                  ? .91
                  : .88,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: BorderSide(
                color: solid
                    ? colors.outline
                    : dark
                    ? Colors.white12
                    : colors.onSurface.withValues(alpha: .07),
              ),
            ),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

Color pandaColor(String token) =>
    token == 'sage' ? const Color(0xffb8a7da) : habitColorForToken(token);

AssetImage actionImage(String id) =>
    AssetImage('assets/android/actions/$id.png');

Widget actionArt(String id, {required double size}) => Image(
  image: actionImage(id),
  width: size,
  height: size,
  excludeFromSemantics: true,
);

Widget templateMark(HabitTemplate template) => actionArt(template.id, size: 38);

Widget habitMark(Habit habit) => Stack(
  alignment: Alignment.bottomRight,
  children: [
    actionArt(
      validIconId(habit.iconId) ?? iconForName(habit.name, habit.type),
      size: 36,
    ),
    Container(
      width: 11,
      height: 11,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: pandaColor(habit.colorToken),
        border: Border.all(color: Colors.white, width: 1.5),
      ),
    ),
  ],
);

Future<void> switchTab(BuildContext context, AppState state, AppTab tab) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await state.selectTab(tab);
  } catch (_) {
    if (messenger.mounted && state.preferences.selectedTab == tab) {
      _notice(messenger, '未能记住当前页面，下次打开可能回到原页面');
    }
  }
}

void notice(BuildContext context, String message) =>
    _notice(ScaffoldMessenger.of(context), message);

void _notice(ScaffoldMessengerState messenger, String message) {
  messenger
    ..removeCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        // The message survives the editor route and its keyboard.
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 88),
      ),
    );
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String detail, {
  String action = '确认',
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(detail),
        scrollable: true,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;
