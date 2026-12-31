import 'package:flutter/material.dart';

const bg = Color(0xff141617),
    surface = Color(0xff212526),
    ink = Color(0xfff5f7f2),
    lime = Color(0xffe0e64d),
    onLime = Color(0xff181a0c),
    active = Color(0xff363b22),
    coral = Color(0xffff837b),
    orange = Color(0xffffb05d),
    muted = Color(0xffb3bab8),
    line = Color(0xff383e3e);
const statusColors = [coral, orange, lime, ink];
BorderRadius radius(double r) => BorderRadius.circular(r);
TextStyle label(
  double size, [
  Color color = ink,
  FontWeight weight = FontWeight.w600,
]) => TextStyle(
  fontSize: size,
  color: color,
  fontWeight: weight,
  letterSpacing: -.35,
);
ThemeData get freshTheme {
  const scheme = ColorScheme.dark(
    surface: surface,
    onSurface: ink,
    primary: lime,
    onPrimary: onLime,
    secondary: lime,
    onSecondary: onLime,
    primaryContainer: active,
    onPrimaryContainer: ink,
    error: coral,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    dividerColor: line,
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      centerTitle: true,
      titleTextStyle: label(19),
      surfaceTintColor: Colors.transparent,
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ink,
      contentTextStyle: TextStyle(color: bg),
      actionTextColor: Color(0xff465500),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 50),
        shape: RoundedRectangleBorder(borderRadius: radius(14)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: surface,
      showDragHandle: true,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      border: OutlineInputBorder(borderRadius: radius(14)),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius(14),
        borderSide: const BorderSide(color: line),
      ),
    ),
  );
}
