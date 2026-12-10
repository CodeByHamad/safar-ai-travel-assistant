import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const safarTeal = Color(0xFF0E7C86);
const safarCoral = Color(0xFFC9441F);

ThemeData safarTheme(Brightness brightness) {
  final isLight = brightness == Brightness.light;
  final colors =
      ColorScheme.fromSeed(
        seedColor: safarTeal,
        brightness: brightness,
      ).copyWith(
        primary: isLight ? safarTeal : const Color(0xFF79D6DE),
        surface: isLight ? Colors.white : const Color(0xFF172629),
        onSurface: isLight ? const Color(0xFF1B2A2F) : const Color(0xFFEAF5F6),
        outlineVariant: isLight
            ? const Color(0xFFD5DFE1)
            : const Color(0xFF3E5559),
      );

  return ThemeData(
    colorScheme: colors,
    scaffoldBackgroundColor: isLight
        ? const Color(0xFFF7FAFA)
        : const Color(0xFF101C1F),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      scrolledUnderElevation: 0,
      systemOverlayStyle: isLight
          ? SystemUiOverlayStyle.dark
          : SystemUiOverlayStyle.light,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.surface,
      indicatorColor: colors.primary.withValues(alpha: 0.14),
      height: 65,
    ),
  );
}
