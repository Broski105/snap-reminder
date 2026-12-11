import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class AppColors {
  static const ground = Color(0xFFF6F5F2);
  static const ink = Color(0xFF16161A);
  static const muted = Color(0xFF55534E);
  static const accent = Color(0xFFFFB23F);
  static const card = Colors.white;
  static const line = Color(0xFFE2DFD8);
  static const urgentBg = Color(0xFFFDE7E1);
  static const urgentInk = Color(0xFF7A1D0D);
  static const ok = Color(0xFF1E6B45);
  static const okBg = Color(0xFFE3F2EA);
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.accent,
      primary: AppColors.ink,
      secondary: AppColors.accent,
      surface: AppColors.ground,
    ),
    scaffoldBackgroundColor: AppColors.ground,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        backgroundColor: AppColors.ink,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        foregroundColor: AppColors.ink,
        side: const BorderSide(color: AppColors.ink, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      side: const BorderSide(color: AppColors.line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}

/// "mer. 17 févr., 10:00" / "Wed 17 Feb, 10:00".
String formatDue(DateTime d, String lang) {
  final pattern = lang == 'fr' ? 'EEE d MMM, HH:mm' : 'EEE d MMM, HH:mm';
  return DateFormat(pattern, lang).format(d);
}

String formatDay(DateTime d, String lang) => DateFormat('EEE d MMM', lang).format(d);
String formatTime(DateTime d) => DateFormat('HH:mm').format(d);
