import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/cupertino.dart';

import 'safar_tokens.dart';

const safarTeal = Color(0xFF0E7C86);
const safarDeepTeal = Color(0xFF0E5C64);
const safarDarkTeal = Color(0xFF0B3F46);
const safarCoral = Color(0xFFC9441F);

ThemeData safarTheme(Brightness brightness) {
  final light = brightness == Brightness.light;
  final colors =
      ColorScheme.fromSeed(
        seedColor: safarTeal,
        brightness: brightness,
      ).copyWith(
        primary: light ? safarTeal : const Color(0xFF8BDBE2),
        onPrimary: light ? Colors.white : safarDarkTeal,
        primaryContainer: light
            ? const Color(0xFFDEF2F2)
            : const Color(0xFF21454A),
        onPrimaryContainer: light ? safarDarkTeal : const Color(0xFFD5F1F3),
        surface: light ? Colors.white : const Color(0xFF1C1C1E),
        onSurface: light ? const Color(0xFF1B2A2F) : const Color(0xFFEAF5F6),
        onSurfaceVariant: light
            ? const Color(0xFF5B6C72)
            : const Color(0xFFB1C6CA),
        surfaceContainerLow: light
            ? const Color(0xFFF2F2F7)
            : const Color(0xFF242426),
        surfaceContainerHigh: light
            ? const Color(0xFFEAF2F3)
            : const Color(0xFF23373B),
        outline: light ? const Color(0xFF71858A) : const Color(0xFF859C9F),
        outlineVariant: light
            ? const Color(0xFFD5DFE1)
            : const Color(0xFF3E5559),
        error: light ? const Color(0xFFB42B2B) : const Color(0xFFFFB4AB),
      );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    fontFamily: 'Inter',
    visualDensity: VisualDensity.standard,
  );
  final typography = base.textTheme;
  final controlShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(SafarCorners.control),
  );
  final cardShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(SafarCorners.card),
  );
  final inputBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(SafarCorners.control),
    borderSide: BorderSide(color: colors.outlineVariant.withValues(alpha: .6)),
  );
  final label = typography.labelLarge?.copyWith(
    fontWeight: FontWeight.w700,
    letterSpacing: .1,
  );
  final buttonOverlay = WidgetStateProperty.resolveWith<Color?>((states) {
    if (states.contains(WidgetState.pressed)) {
      return colors.primary.withValues(alpha: .22);
    }
    if (states.contains(WidgetState.hovered)) {
      return colors.primary.withValues(alpha: .13);
    }
    if (states.contains(WidgetState.focused)) {
      return colors.primary.withValues(alpha: .16);
    }
    return null;
  });
  final clickCursor = WidgetStateProperty.resolveWith<MouseCursor>(
    (states) => states.contains(WidgetState.disabled)
        ? SystemMouseCursors.basic
        : SystemMouseCursors.click,
  );

  return base.copyWith(
    extensions: [light ? SafarStatusColors.light : SafarStatusColors.dark],
    cupertinoOverrideTheme: CupertinoThemeData(
      brightness: brightness,
      primaryColor: colors.primary,
      scaffoldBackgroundColor: light
          ? const Color(0xFFF2F2F7)
          : const Color(0xFF101012),
    ),
    splashFactory: NoSplash.splashFactory,
    scaffoldBackgroundColor: light
        ? const Color(0xFFF2F2F7)
        : const Color(0xFF101012),
    textTheme: typography.copyWith(
      headlineSmall: typography.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -.55,
      ),
      titleLarge: typography.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -.3,
      ),
      titleMedium: typography.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
      ),
      bodyMedium: typography.bodyMedium?.copyWith(
        height: 1.4,
        letterSpacing: .1,
      ),
      bodySmall: typography.bodySmall?.copyWith(
        height: 1.35,
        letterSpacing: .15,
      ),
      labelLarge: label,
    ),
    appBarTheme: base.appBarTheme.copyWith(
      backgroundColor: Colors.transparent,
      foregroundColor: colors.onSurface,
      titleTextStyle: typography.titleLarge?.copyWith(
        color: colors.onSurface,
        fontSize: 24,
        fontWeight: FontWeight.w800,
        letterSpacing: -.45,
      ),
      scrolledUnderElevation: 0,
      systemOverlayStyle: light
          ? SystemUiOverlayStyle.dark
          : SystemUiOverlayStyle.light,
    ),
    cardTheme: CardThemeData(
      color: colors.surface,
      surfaceTintColor: Colors.transparent,
      shape: cardShape,
      elevation: 0,
      margin: const EdgeInsets.all(4),
      shadowColor: colors.shadow.withValues(alpha: .06),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style:
          FilledButton.styleFrom(
            minimumSize: const Size(44, 44),
            shape: controlShape,
            textStyle: label,
            elevation: 1,
          ).copyWith(
            overlayColor: buttonOverlay,
            mouseCursor: clickCursor,
            elevation: WidgetStateProperty.resolveWith<double>(
              (states) => states.contains(WidgetState.pressed)
                  ? 1
                  : states.contains(WidgetState.hovered)
                  ? 5
                  : 1,
            ),
          ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style:
          OutlinedButton.styleFrom(
            minimumSize: const Size(44, 44),
            shape: controlShape,
            textStyle: label,
            side: BorderSide(color: colors.outline),
          ).copyWith(
            overlayColor: buttonOverlay,
            mouseCursor: clickCursor,
            backgroundColor: WidgetStateProperty.resolveWith<Color?>(
              (states) => states.contains(WidgetState.hovered)
                  ? colors.primary.withValues(alpha: .07)
                  : null,
            ),
          ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(44, 44))
          .copyWith(overlayColor: buttonOverlay, mouseCursor: clickCursor),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style:
          ElevatedButton.styleFrom(
            minimumSize: const Size(44, 44),
            shape: controlShape,
            textStyle: label,
            elevation: 1,
          ).copyWith(
            overlayColor: buttonOverlay,
            mouseCursor: clickCursor,
            elevation: WidgetStateProperty.resolveWith<double>(
              (states) => states.contains(WidgetState.pressed)
                  ? 1
                  : states.contains(WidgetState.hovered)
                  ? 5
                  : 1,
            ),
          ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        overlayColor: buttonOverlay,
        mouseCursor: clickCursor,
        backgroundColor: WidgetStateProperty.resolveWith<Color?>(
          (states) => states.contains(WidgetState.hovered)
              ? colors.primary.withValues(alpha: .08)
              : null,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      errorMaxLines: 3,
      filled: true,
      fillColor: colors.surfaceContainerLow,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: inputBorder.copyWith(
        borderSide: BorderSide(color: colors.primary, width: 2),
      ),
      errorBorder: inputBorder.copyWith(
        borderSide: BorderSide(color: colors.error),
      ),
      focusedErrorBorder: inputBorder.copyWith(
        borderSide: BorderSide(color: colors.error, width: 2),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SafarCorners.control),
      ),
      side: BorderSide(color: colors.outlineVariant),
      selectedColor: colors.primaryContainer,
    ),
    dividerTheme: DividerThemeData(color: colors.outlineVariant, thickness: 1),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 3),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      iconColor: colors.primary,
    ),
    navigationDrawerTheme: NavigationDrawerThemeData(
      backgroundColor: colors.surface,
      indicatorColor: colors.primary.withValues(alpha: .10),
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      tileHeight: 56,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.surface,
      indicatorColor: colors.primaryContainer,
      elevation: 0,
      height: 65,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => typography.labelMedium?.copyWith(
          color: states.contains(WidgetState.selected)
              ? colors.onPrimaryContainer
              : colors.onSurfaceVariant,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          letterSpacing: .05,
        ),
      ),
    ),
  );
}
