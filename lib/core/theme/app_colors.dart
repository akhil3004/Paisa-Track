import 'package:flutter/material.dart';

/// Single source of truth for PaisaTrack's visual palette.
///
/// Widgets should not hardcode colour values. Use these tokens or the
/// Material theme derived from them.
abstract final class AppColors {
  static const Color background = Color(0xFF10131C);
  static const Color backgroundSecondary = Color(0xFF171D2A);
  static const Color card = Color(0xFF1D2638);
  static const Color surfaceElevated = Color(0xFF293348);

  static const Color primary = Color(0xFF5C9CFF);
  static const Color income = Color(0xFF56D6A0);
  static const Color expense = Color(0xFFFF818A);
  static const Color warning = Color(0xFFF1B65A);

  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFFA7B0C2);

  static const Color divider = Color(0xFF374155);

  static const Color onPrimary = Color(0xFF07111F);
  static const Color transparent = Colors.transparent;
}

abstract final class AppRadii {
  static const double small = 10;
  static const double medium = 14;
  static const double large = 18;
  static const double extraLarge = 22;
}

abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
}
