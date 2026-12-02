import 'dart:ui' as ui show FontFeature;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

const diaryTitle = 'دفتر خاطره‌ها';
const diaryFont = 'Vazirmatn';
const welcomeBackground = 'assets/images/welcome_background.webp';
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
  final theme = ThemeData(
    useMaterial3: true,
    fontFamily: diaryFont,
    textTheme: const TextTheme(
      displayLarge: TextStyle(fontWeight: FontWeight.w700),
      displayMedium: TextStyle(fontWeight: FontWeight.w700),
      displaySmall: TextStyle(fontWeight: FontWeight.w700),
      headlineLarge: TextStyle(fontWeight: FontWeight.w700),
      headlineMedium: TextStyle(fontWeight: FontWeight.w700),
      headlineSmall: TextStyle(fontWeight: FontWeight.w700),
      titleLarge: TextStyle(fontWeight: FontWeight.w700),
      titleMedium: TextStyle(fontWeight: FontWeight.w600),
      titleSmall: TextStyle(fontWeight: FontWeight.w500),
      bodyLarge: TextStyle(fontWeight: FontWeight.w400),
      bodyMedium: TextStyle(fontWeight: FontWeight.w400),
      bodySmall: TextStyle(fontWeight: FontWeight.w400),
      labelLarge: TextStyle(fontWeight: FontWeight.w600),
      labelMedium: TextStyle(fontWeight: FontWeight.w500),
      labelSmall: TextStyle(fontWeight: FontWeight.w500),
    ).apply(fontFamily: diaryFont),
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    appBarTheme: const AppBarTheme(backgroundColor: background, foregroundColor: ink),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,
      labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
        fontFamily: diaryFont,
        fontSize: 12,
        color: states.contains(WidgetState.selected) ? darkPurple : ink,
        fontWeight: states.contains(WidgetState.selected)
            ? FontWeight.w600
            : FontWeight.w500,
      )),
    ),
    listTileTheme: const ListTileThemeData(
      subtitleTextStyle: TextStyle(
        fontFamily: diaryFont,
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: Color(0xFF665773),
      ),
    ),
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
  final text = theme.textTheme;
  // The Persian picker can pass Latin digits to Text. Vazirmatn's ss01
  // renders their Persian glyphs without changing input or date parsing.
  TextStyle? calendarStyle(TextStyle? style) =>
      style?.copyWith(fontFeatures: const [ui.FontFeature.enable('ss01')]);
  return theme.copyWith(
    cupertinoOverrideTheme: CupertinoThemeData(
      primaryColor: purple,
      textTheme: CupertinoTextThemeData(
        textStyle: text.bodyLarge,
        actionTextStyle: text.labelLarge?.copyWith(color: purple),
        tabLabelTextStyle: text.labelSmall,
        navTitleTextStyle: text.titleLarge,
        navLargeTitleTextStyle: text.headlineLarge,
        navActionTextStyle: text.labelLarge?.copyWith(color: purple),
        pickerTextStyle: text.titleMedium,
        dateTimePickerTextStyle: text.titleMedium,
      ),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: surface,
      headerHeadlineStyle: calendarStyle(text.headlineMedium),
      headerHelpStyle: calendarStyle(text.labelMedium),
      weekdayStyle: calendarStyle(text.labelMedium),
      dayStyle: calendarStyle(text.titleSmall),
      yearStyle: calendarStyle(text.titleSmall),
      cancelButtonStyle: TextButton.styleFrom(textStyle: text.labelLarge),
      confirmButtonStyle: TextButton.styleFrom(textStyle: text.labelLarge),
    ),
  );
}
