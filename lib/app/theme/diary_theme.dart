import 'package:flutter/material.dart';

const diaryTitle = 'دفتر خاطره‌ها';
const purple = Color(0xFF803DA5);
const lavender = Color(0xFFA66AC7);
const darkPurple = Color(0xFF582477);
const background = Color(0xFFF3EDF9);
const surface = Color(0xFFFCFAFF);
const ink = Color(0xFF291B35);
const muted = Color(0xFF81738E);
const border = Color(0xFFDED3E8);
const danger = Color(0xFFD32F2F);
const gap = 16.0;

ThemeData diaryTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: purple).copyWith(
    primary: purple,
    secondary: lavender,
    surface: surface,
    onSurface: ink,
    outlineVariant: border,
    error: danger,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    appBarTheme: const AppBarTheme(backgroundColor: background, foregroundColor: ink),
    navigationBarTheme: const NavigationBarThemeData(backgroundColor: surface),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 1,
      shadowColor: darkPurple.withValues(alpha: .14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(gap)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(gap),
        borderSide: const BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(gap),
        borderSide: const BorderSide(color: border),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: purple,
      foregroundColor: Colors.white,
    ),
  );
}
