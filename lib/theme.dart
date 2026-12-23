import 'package:flutter/material.dart';

class C {
  static const Color cream = Colors.white;
  static const Color card = Colors.white;
  static const Color panel = Color(0xFFF5F5F6);
  static const Color ink = Colors.black;
  static const Color inkSoft = Color(0xFF69696F);
  static const Color line = Color(0xFFE6E6E9);
  static const Color green = Color(0xFF34C759);
  static const Color danger = Color(0xFFB94338);
  static const Color warmDeep = ink;

  // Warna ilustrasi Pari Saku.
  static const Color petrol = Color(0xFF103D40);
  static const Color warm = Color(0xFFD5F58A);
  static const Color mint = Color(0xFF60C9AA);
  static const Color mintDeep = Color(0xFF006D64);
  static const Color rose = Color(0xFFFFA797);
  static const Color mascotBody = mintDeep;
  static const Color mascotLine = petrol;

  static const List<Color> palette = <Color>[
    Color(0xFFFF8A21),
    Color(0xFF00B7AB),
    Color(0xFF2985FF),
    Color(0xFFFF635A),
    Color(0xFF9565ED),
    Color(0xFFFF5085),
    Color(0xFF34B66C),
    Color(0xFF757581),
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

ThemeData sakuTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: C.ink).copyWith(
    primary: C.ink,
    onPrimary: C.card,
    primaryContainer: C.panel,
    onPrimaryContainer: C.ink,
    secondary: C.ink,
    onSecondary: C.card,
    secondaryContainer: C.panel,
    onSecondaryContainer: C.ink,
    surface: C.card,
    surfaceContainer: C.panel,
    surfaceContainerLow: C.panel,
    surfaceContainerHigh: C.panel,
    surfaceContainerHighest: C.panel,
    onSurface: C.ink,
    onSurfaceVariant: C.inkSoft,
    outline: C.inkSoft,
    outlineVariant: C.line,
    error: C.danger,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: C.cream,
    fontFamilyFallback: const ['Roboto', 'sans-serif'],
    dividerColor: C.line,
    dividerTheme:
        const DividerThemeData(color: C.line, thickness: 0.5, space: 1),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) return null;
        return states.contains(WidgetState.selected) ? C.green : C.line;
      }),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: C.cream,
      foregroundColor: C.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: C.ink,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
      ),
    ),
    cardTheme: const CardThemeData(
      color: C.panel,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20))),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: C.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: C.ink,
        foregroundColor: C.card,
        minimumSize: const Size(48, 50),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        shape: const StadiumBorder(),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: C.card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      indicatorColor: C.panel,
      height: 70,
      iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? C.ink : C.inkSoft,
          )),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 12,
          color: selected ? C.ink : C.inkSoft,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        );
      }),
    ),
  );
}
