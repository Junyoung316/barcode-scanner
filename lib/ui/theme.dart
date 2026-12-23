import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// 라벨 프린터 목업과 같은 색
class AppColors {
  static const ink = Color(0xFF17191C);
  static const sub = Color(0xFF5F6670);
  static const sub2 = Color(0xFF4A5058);
  static const mono = Color(0xFF3A3F45);
  static const line = Color(0xFFD5D8D2);
  static const divider = Color(0xFFE6E8E3);
  static const soft = Color(0xFFF3F4F1);
  static const ground = Color(0xFFEEF0EC);
  static const segment = Color(0xFFE2E5DF);
  static const blue = Color(0xFF1F4FD1);
  static const blueSoft = Color(0xFFE8EEFF);
  static const selected = Color(0xFFEEF3FF);
  static const green = Color(0xFF1B7A43);
  static const greenDot = Color(0xFF2E9E66);
  static const greenSoft = Color(0xFFE6F4EA);
  static const red = Color(0xFFB4362B);
  static const redSoft = Color(0xFFFDECEA);
  static const amber = Color(0xFF8A4B00);
  static const amberSoft = Color(0xFFFFF1DB);
  static const camera = Color(0xFF17191C);
  static const cameraFail = Color(0xFF2A1A19);
}

TextStyle monoStyle({double size = 13, Color color = AppColors.mono, FontWeight weight = FontWeight.w500}) =>
    GoogleFonts.ibmPlexMono(fontSize: size, color: color, fontWeight: weight);

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: AppColors.blue, primary: AppColors.blue, surface: Colors.white),
    scaffoldBackgroundColor: AppColors.ground,
  );
  final text = GoogleFonts.ibmPlexSansKrTextTheme(base.textTheme).apply(
    bodyColor: AppColors.ink,
    displayColor: AppColors.ink,
  );
  return base.copyWith(
    textTheme: text,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: GoogleFonts.ibmPlexSansKr(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        backgroundColor: Colors.white,
        minimumSize: const Size(0, 40),
        side: const BorderSide(color: AppColors.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: GoogleFonts.ibmPlexSansKr(fontSize: 13, fontWeight: FontWeight.w500),
      ),
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.blue : const Color(0xFFC9CED6),
      ),
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
