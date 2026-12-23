import 'package:flutter/material.dart';

class C {
  static const green = Color(0xFF34C759);

  static const List<Color> palette = <Color>[
    Color(0xFFFF9500),
    Color(0xFF00A6A6),
    Color(0xFF007AFF),
    Color(0xFFFF3B30),
    Color(0xFFAF52DE),
    Color(0xFFFF2D55),
    green,
    Color(0xFF636366),
  ];

  static (Color, IconData) category(String name) => switch (name) {
    'Makanan' => (palette[0], Icons.restaurant_rounded),
    'Transportasi' => (palette[1], Icons.directions_car_rounded),
    'Belanja' => (palette[2], Icons.shopping_bag_rounded),
    'Tagihan' => (palette[3], Icons.receipt_long_rounded),
    'Hiburan' => (palette[4], Icons.movie_rounded),
    'Kesehatan' => (palette[5], Icons.favorite_rounded),
    'Pendidikan' => (palette[6], Icons.school_rounded),
    _ => (palette[7], Icons.more_horiz_rounded),
  };
}

class CategoryBadge extends StatelessWidget {
  final String category;
  const CategoryBadge(this.category, {super.key});

  @override
  Widget build(BuildContext context) {
    final (color, icon) = C.category(category);
    return CircleAvatar(
      radius: 17,
      backgroundColor: color,
      child: Icon(icon, size: 18, color: Colors.white),
    );
  }
}

extension SakuColors on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
}

ThemeData sakuTheme([Brightness brightness = Brightness.light]) {
  final dark = brightness == Brightness.dark;
  final surface = dark ? Colors.black : Colors.white;
  final ink = dark ? Colors.white : Colors.black;
  final panel = dark ? const Color(0xFF1C1C1E) : const Color(0xFFF2F2F7);
  final secondaryText = dark
      ? const Color(0xFFC7C7CC)
      : const Color(0xFF48484A);
  final line = dark ? const Color(0xFF38383A) : const Color(0xFFC6C6C8);
  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF007AFF),
        brightness: brightness,
      ).copyWith(
        primary: ink,
        onPrimary: surface,
        primaryContainer: panel,
        onPrimaryContainer: ink,
        secondary: ink,
        onSecondary: surface,
        secondaryContainer: panel,
        onSecondaryContainer: ink,
        surface: surface,
        surfaceContainer: panel,
        surfaceContainerLow: panel,
        surfaceContainerHigh: panel,
        surfaceContainerHighest: dark
            ? const Color(0xFF2C2C2E)
            : const Color(0xFFE5E5EA),
        onSurface: ink,
        onSurfaceVariant: secondaryText,
        outline: secondaryText,
        outlineVariant: line,
        error: dark ? const Color(0xFFFF453A) : const Color(0xFFD70015),
      );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: surface,
    fontFamilyFallback: const ['Roboto', 'sans-serif'],
    dividerColor: line,
    dividerTheme: DividerThemeData(color: line, thickness: 0.5, space: 1),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) return null;
        return states.contains(WidgetState.selected)
            ? (dark ? const Color(0xFF30D158) : C.green)
            : line;
      }),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: surface,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: ink,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
      ),
    ),
    cardTheme: CardThemeData(
      color: panel,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(20)),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: ink,
        foregroundColor: surface,
        minimumSize: const Size(48, 50),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        shape: const StadiumBorder(),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      indicatorColor: ink,
      height: 70,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? surface
              : secondaryText,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 12,
          color: selected ? ink : secondaryText,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        );
      }),
    ),
  );
}
