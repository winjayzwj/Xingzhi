import 'package:flutter/material.dart';

@immutable
class XingzhiTokens extends ThemeExtension<XingzhiTokens> {
  const XingzhiTokens({
    required this.background,
    required this.surface,
    required this.surfaceMuted,
    required this.primaryText,
    required this.secondaryText,
    required this.brand,
    required this.brandSoft,
    required this.critical,
    required this.criticalSoft,
    required this.accent,
    required this.accentSoft,
    required this.danger,
    required this.dangerSoft,
    required this.divider,
    required this.shadow,
  });

  final Color background;
  final Color surface;
  final Color surfaceMuted;
  final Color primaryText;
  final Color secondaryText;
  final Color brand;
  final Color brandSoft;
  final Color critical;
  final Color criticalSoft;
  final Color accent;
  final Color accentSoft;
  final Color danger;
  final Color dangerSoft;
  final Color divider;
  final Color shadow;

  static XingzhiTokens light() => const XingzhiTokens(
    background: Color(0xFFF6F8FC),
    surface: Color(0xFFFFFFFF),
    surfaceMuted: Color(0xFFEEF2F8),
    primaryText: Color(0xFF161B2D),
    secondaryText: Color(0xFF697287),
    brand: Color(0xFF3970FF),
    brandSoft: Color(0xFFEAF0FF),
    critical: Color(0xFFF78080),
    criticalSoft: Color(0xFFFFF0F0),
    accent: Color(0xFF2DE5F6),
    accentSoft: Color(0xFFE4FBFE),
    danger: Color(0xFFB3261E),
    dangerSoft: Color(0xFFFDECEB),
    divider: Color(0xFFE4E9F2),
    shadow: Color(0x160F172A),
  );

  static XingzhiTokens dark() => const XingzhiTokens(
    background: Color(0xFF0D1220),
    surface: Color(0xFF151C2E),
    surfaceMuted: Color(0xFF1E2639),
    primaryText: Color(0xFFF3F6FF),
    secondaryText: Color(0xFFAAB2C4),
    brand: Color(0xFF6E93FF),
    brandSoft: Color(0xFF24355F),
    critical: Color(0xFFFFA29B),
    criticalSoft: Color(0xFF45262A),
    accent: Color(0xFF5BEAF7),
    accentSoft: Color(0xFF153C43),
    danger: Color(0xFFFF5C52),
    dangerSoft: Color(0xFF47201F),
    divider: Color(0xFF252E44),
    shadow: Color(0x66000000),
  );

  static XingzhiTokens of(BuildContext context) {
    return Theme.of(context).extension<XingzhiTokens>() ?? light();
  }

  @override
  XingzhiTokens copyWith({
    Color? background,
    Color? surface,
    Color? surfaceMuted,
    Color? primaryText,
    Color? secondaryText,
    Color? brand,
    Color? brandSoft,
    Color? critical,
    Color? criticalSoft,
    Color? accent,
    Color? accentSoft,
    Color? danger,
    Color? dangerSoft,
    Color? divider,
    Color? shadow,
  }) {
    return XingzhiTokens(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      primaryText: primaryText ?? this.primaryText,
      secondaryText: secondaryText ?? this.secondaryText,
      brand: brand ?? this.brand,
      brandSoft: brandSoft ?? this.brandSoft,
      critical: critical ?? this.critical,
      criticalSoft: criticalSoft ?? this.criticalSoft,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      divider: divider ?? this.divider,
      shadow: shadow ?? this.shadow,
    );
  }

  @override
  XingzhiTokens lerp(ThemeExtension<XingzhiTokens>? other, double t) {
    if (other is! XingzhiTokens) return this;
    return XingzhiTokens(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      primaryText: Color.lerp(primaryText, other.primaryText, t)!,
      secondaryText: Color.lerp(secondaryText, other.secondaryText, t)!,
      brand: Color.lerp(brand, other.brand, t)!,
      brandSoft: Color.lerp(brandSoft, other.brandSoft, t)!,
      critical: Color.lerp(critical, other.critical, t)!,
      criticalSoft: Color.lerp(criticalSoft, other.criticalSoft, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
    );
  }
}

ThemeData buildLightTheme() =>
    _buildTheme(Brightness.light, XingzhiTokens.light());

ThemeData buildDarkTheme() =>
    _buildTheme(Brightness.dark, XingzhiTokens.dark());

ThemeData _buildTheme(Brightness brightness, XingzhiTokens tokens) {
  final colorScheme =
      ColorScheme.fromSeed(
        seedColor: tokens.brand,
        brightness: brightness,
      ).copyWith(
        primary: tokens.brand,
        onPrimary: Colors.white,
        surface: tokens.surface,
        onSurface: tokens.primaryText,
        error: tokens.danger,
      );
  final baseText = TextTheme(
    headlineLarge: TextStyle(
      fontSize: 28,
      height: 1.2,
      fontWeight: FontWeight.w700,
      letterSpacing: 0,
    ),
    headlineMedium: TextStyle(
      fontSize: 24,
      height: 1.25,
      fontWeight: FontWeight.w700,
      letterSpacing: 0,
    ),
    titleLarge: TextStyle(
      fontSize: 20,
      height: 1.3,
      fontWeight: FontWeight.w700,
      letterSpacing: 0,
    ),
    titleMedium: TextStyle(
      fontSize: 17,
      height: 1.35,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
    ),
    titleSmall: TextStyle(
      fontSize: 15,
      height: 1.4,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
    ),
    bodyLarge: TextStyle(
      fontSize: 15,
      height: 1.5,
      fontWeight: FontWeight.w400,
      letterSpacing: 0,
    ),
    bodyMedium: TextStyle(
      fontSize: 14,
      height: 1.5,
      fontWeight: FontWeight.w400,
      letterSpacing: 0,
    ),
    bodySmall: TextStyle(
      fontSize: 12,
      height: 1.45,
      fontWeight: FontWeight.w400,
      letterSpacing: 0,
    ),
    labelLarge: TextStyle(
      fontSize: 14,
      height: 1.3,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
    ),
    labelMedium: TextStyle(
      fontSize: 12,
      height: 1.3,
      fontWeight: FontWeight.w500,
      letterSpacing: 0,
    ),
    labelSmall: TextStyle(
      fontSize: 11,
      height: 1.3,
      fontWeight: FontWeight.w500,
      letterSpacing: 0,
    ),
  ).apply(bodyColor: tokens.primaryText, displayColor: tokens.primaryText);

  final inputBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide.none,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: tokens.background,
    canvasColor: tokens.background,
    extensions: [tokens],
    textTheme: baseText,
    splashColor: Colors.transparent,
    highlightColor: Colors.transparent,
    hoverColor: Colors.transparent,
    appBarTheme: AppBarTheme(
      backgroundColor: tokens.background,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: tokens.primaryText,
      titleTextStyle: baseText.titleMedium,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: tokens.primaryText,
      contentTextStyle: baseText.bodyMedium!.copyWith(color: tokens.background),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: tokens.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: tokens.surfaceMuted,
      hintStyle: baseText.bodyMedium!.copyWith(color: tokens.secondaryText),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: tokens.brand, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: tokens.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: tokens.danger, width: 1.5),
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: tokens.brand,
      selectionColor: tokens.brandSoft,
      selectionHandleColor: tokens.brand,
    ),
    dividerTheme: DividerThemeData(
      color: tokens.divider,
      thickness: 1,
      space: 1,
    ),
    iconTheme: IconThemeData(color: tokens.primaryText, size: 22),
    visualDensity: VisualDensity.standard,
  );
}
