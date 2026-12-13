import 'package:flutter/material.dart';

abstract final class SafarSpacing {
  static const tight = 4.0;
  static const small = 8.0;
  static const medium = 12.0;
  static const page = 16.0;
  static const section = 24.0;
  static const large = 32.0;
}

abstract final class SafarCorners {
  static const control = 12.0;
  static const card = 16.0;
  static const feature = 24.0;
}

abstract final class SafarMotion {
  static const feedback = Duration(milliseconds: 100);
  static const micro = Duration(milliseconds: 180);
  static const transition = Duration(milliseconds: 300);
  static const entrance = Duration(milliseconds: 450);
  static const success = Duration(milliseconds: 650);
  static const enterCurve = Curves.easeOutCubic;
  static const changeCurve = Curves.easeInOutCubic;
}

@immutable
class SafarStatusColors extends ThemeExtension<SafarStatusColors> {
  const SafarStatusColors({
    required this.success,
    required this.warning,
    required this.occupied,
    required this.reserved,
  });

  static const light = SafarStatusColors(
    success: Color(0xFF1E7A52),
    warning: Color(0xFF7A4B00),
    occupied: Color(0xFF4C5E85),
    reserved: Color(0xFF4C696D),
  );

  static const dark = SafarStatusColors(
    success: Color(0xFF87D9AD),
    warning: Color(0xFFF5BF75),
    occupied: Color(0xFFB1BFE9),
    reserved: Color(0xFFA0CAD0),
  );

  final Color success;
  final Color warning;
  final Color occupied;
  final Color reserved;

  @override
  SafarStatusColors copyWith({
    Color? success,
    Color? warning,
    Color? occupied,
    Color? reserved,
  }) => SafarStatusColors(
    success: success ?? this.success,
    warning: warning ?? this.warning,
    occupied: occupied ?? this.occupied,
    reserved: reserved ?? this.reserved,
  );

  @override
  SafarStatusColors lerp(covariant SafarStatusColors? other, double t) {
    if (other == null) return this;
    return SafarStatusColors(
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      occupied: Color.lerp(occupied, other.occupied, t)!,
      reserved: Color.lerp(reserved, other.reserved, t)!,
    );
  }
}
