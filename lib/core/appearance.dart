import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'brand.dart';

const themeKey = 'wassel.dark';
final appearance = ValueNotifier(ThemeMode.light);

Future<void> restoreAppearance() async {
  try {
    final dark = await SharedPreferencesAsync().getBool(themeKey) ?? false;
    appearance.value = dark ? ThemeMode.dark : ThemeMode.light;
  } catch (_) {
    appearance.value = ThemeMode.light;
  }
}

Future<void> setDark(bool dark) async {
  await SharedPreferencesAsync().setBool(themeKey, dark);
  appearance.value = dark ? ThemeMode.dark : ThemeMode.light;
}

ThemeData snackTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final background = dark ? const Color(0xff0d1424) : const Color(0xfff7f8fb);
  final surface = dark ? const Color(0xff172038) : Colors.white;
  final text = dark ? const Color(0xfff5f6fa) : navy;
  final muted = dark ? const Color(0xffb4bed4) : const Color(0xff59667c);
  final line = dark ? const Color(0xff33415e) : const Color(0xffdce1ea);
  final primary = dark ? gold : navy;
  final scheme = ColorScheme.fromSeed(seedColor: navy, brightness: brightness)
      .copyWith(
        primary: primary,
        onPrimary: dark ? navy : Colors.white,
        secondary: primary,
        onSecondary: dark ? navy : Colors.white,
        secondaryContainer: gold,
        onSecondaryContainer: navy,
        primaryContainer: gold,
        onPrimaryContainer: navy,
        surface: surface,
        surfaceContainer: surface,
        surfaceContainerLow: surface,
        surfaceContainerHighest: background,
        onSurface: text,
        onSurfaceVariant: muted,
        outline: muted,
        outlineVariant: line,
        surfaceTint: Colors.transparent,
      );
  const buttonText = TextStyle(
    fontFamily: 'Cairo',
    fontWeight: FontWeight.w800,
    fontSize: 15,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  OutlineInputBorder border(Color color, [double width = 1.3]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: width),
      );
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Cairo',
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    cardTheme: CardThemeData(
      margin: const EdgeInsets.symmetric(vertical: 6),
      color: surface,
      elevation: dark ? 0 : 2,
      shadowColor: const Color(0x2614213d),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: line.withValues(alpha: .52)),
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: gold,
      foregroundColor: navy,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        fontFamily: 'Cairo',
        fontSize: 20,
        fontWeight: FontWeight.w800,
        color: navy,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(22)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,
      indicatorColor: gold,
      elevation: 4,
      shadowColor: const Color(0x3314213d),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final active = states.contains(WidgetState.selected);
        return TextStyle(
          fontFamily: 'Cairo',
          fontSize: 12,
          fontWeight: active ? FontWeight.w800 : FontWeight.w600,
          color: active ? text : muted,
        );
      }),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: background,
      prefixIconColor: muted,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      labelStyle: TextStyle(color: muted, fontSize: 15),
      border: border(line),
      enabledBorder: border(line),
      focusedBorder: border(gold, 2),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 50),
        textStyle: buttonText,
        shape: shape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 50),
        textStyle: buttonText,
        shape: shape,
        foregroundColor: text,
        side: BorderSide(color: line, width: 1.4),
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: text,
      subtitleTextStyle: TextStyle(
        fontFamily: 'Cairo',
        color: muted,
        fontSize: 13,
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
