import 'package:flutter/material.dart';

/// Design tokens shared with the web app.
/// Palette = competition bumper plates. Each colour has ONE job:
///   blue = primary action, green = paid / active / inside,
///   yellow = due soon / attention, red = overdue / inactive / destructive.
/// Plate colours are identical in both themes (a real plate doesn't change colour with the lights).
class Plate {
  static const blue = Color(0xFF1D57BE);
  static const green = Color(0xFF17804A);
  static const yellow = Color(0xFFE8B400);
  static const red = Color(0xFFC8322B);
  static const navy = Color(0xFF123B86);
  static const grey = Color(0xFF6B757F);
}

@immutable
class Tokens extends ThemeExtension<Tokens> {
  final Color bg, surface, surface2, surface3, ink, ink2, ink3, line, lineStrong;
  final Color blue, blueSoft, green, greenSoft, yellow, yellowSoft, red, redSoft, onSolid;

  const Tokens({
    required this.bg, required this.surface, required this.surface2, required this.surface3,
    required this.ink, required this.ink2, required this.ink3, required this.line, required this.lineStrong,
    required this.blue, required this.blueSoft, required this.green, required this.greenSoft,
    required this.yellow, required this.yellowSoft, required this.red, required this.redSoft, required this.onSolid,
  });

  static const light = Tokens(
    bg: Color(0xFFE9ECEF), surface: Color(0xFFFFFFFF), surface2: Color(0xFFF4F6F8), surface3: Color(0xFFE2E6EA),
    ink: Color(0xFF1B2229), ink2: Color(0xFF55606B), ink3: Color(0xFF85909A), line: Color(0xFFD4DAE0), lineStrong: Color(0xFFB8C0C8),
    blue: Color(0xFF1D57BE), blueSoft: Color(0xFFDDE7F8), green: Color(0xFF17804A), greenSoft: Color(0xFFDBF0E3),
    yellow: Color(0xFFA87C00), yellowSoft: Color(0xFFFBF0CC), red: Color(0xFFBF3029), redSoft: Color(0xFFF8DFDC), onSolid: Colors.white,
  );

  static const dark = Tokens(
    bg: Color(0xFF161A1F), surface: Color(0xFF1E242A), surface2: Color(0xFF252C33), surface3: Color(0xFF2E363F),
    ink: Color(0xFFE6EAEE), ink2: Color(0xFFA1ABB5), ink3: Color(0xFF6E7984), line: Color(0xFF313942), lineStrong: Color(0xFF46505A),
    blue: Color(0xFF5D8FF0), blueSoft: Color(0xFF1D2D4A), green: Color(0xFF48C380), greenSoft: Color(0xFF173426),
    yellow: Color(0xFFF0C33C), yellowSoft: Color(0xFF3A3118), red: Color(0xFFF0675D), redSoft: Color(0xFF432321), onSolid: Color(0xFF0D1522),
  );

  @override
  Tokens copyWith() => this;

  @override
  Tokens lerp(ThemeExtension<Tokens>? other, double t) => t < 0.5 ? this : (other as Tokens? ?? this);
}

extension TokensX on BuildContext {
  Tokens get tk => Theme.of(this).extension<Tokens>()!;
  TextTheme get tt => Theme.of(this).textTheme;
}

const display = 'BarlowCondensed';
const body = 'Barlow';

/// Big condensed numerals (scoreboard, amounts)
TextStyle numStyle(BuildContext c, {double size = 28, FontWeight weight = FontWeight.w600, Color? color}) => TextStyle(
      fontFamily: display, fontSize: size, fontWeight: weight, height: 1.05, color: color ?? c.tk.ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

ThemeData buildTheme(Brightness b) {
  final t = b == Brightness.dark ? Tokens.dark : Tokens.light;
  final scheme = ColorScheme(
    brightness: b,
    primary: t.blue, onPrimary: b == Brightness.dark ? const Color(0xFF0D1522) : Colors.white,
    primaryContainer: t.blueSoft, onPrimaryContainer: t.blue,
    secondary: t.green, onSecondary: t.onSolid, secondaryContainer: t.greenSoft, onSecondaryContainer: t.green,
    tertiary: Plate.yellow, onTertiary: const Color(0xFF1B2229),
    error: t.red, onError: t.onSolid, errorContainer: t.redSoft, onErrorContainer: t.red,
    surface: t.surface, onSurface: t.ink, onSurfaceVariant: t.ink2,
    surfaceContainerLowest: t.surface, surfaceContainerLow: t.surface2, surfaceContainer: t.surface2,
    surfaceContainerHigh: t.surface3, surfaceContainerHighest: t.surface3,
    outline: t.lineStrong, outlineVariant: t.line,
    shadow: Colors.black, scrim: Colors.black, inverseSurface: t.ink, onInverseSurface: t.bg, inversePrimary: t.blueSoft,
  );

  TextStyle d(double s, [FontWeight w = FontWeight.w600]) => TextStyle(fontFamily: display, fontSize: s, fontWeight: w, height: 1.1, color: t.ink);
  TextStyle x(double s, [FontWeight w = FontWeight.w400, Color? c]) => TextStyle(fontFamily: body, fontSize: s, fontWeight: w, height: 1.4, color: c ?? t.ink);

  final text = TextTheme(
    displayLarge: d(56, FontWeight.w700), displayMedium: d(44, FontWeight.w700), displaySmall: d(36, FontWeight.w700),
    headlineLarge: d(32), headlineMedium: d(28), headlineSmall: d(24),
    titleLarge: d(21), titleMedium: x(16, FontWeight.w600), titleSmall: x(14, FontWeight.w600),
    bodyLarge: x(16), bodyMedium: x(14.5), bodySmall: x(12.5, FontWeight.w400, t.ink2),
    labelLarge: x(14.5, FontWeight.w600), labelMedium: x(12.5, FontWeight.w500, t.ink2), labelSmall: x(11.5, FontWeight.w500, t.ink3),
  );

  final r6 = RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));
  return ThemeData(
    useMaterial3: true,
    brightness: b,
    colorScheme: scheme,
    scaffoldBackgroundColor: t.bg,
    fontFamily: body,
    textTheme: text,
    extensions: [t],
    dividerTheme: DividerThemeData(color: t.line, space: 1, thickness: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: t.bg, foregroundColor: t.ink, elevation: 0, scrolledUnderElevation: 0, centerTitle: false,
      titleTextStyle: d(24), surfaceTintColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(
      color: t.surface, elevation: 0, margin: EdgeInsets.zero, surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: t.line)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: t.surface, indicatorColor: t.blueSoft, surfaceTintColor: Colors.transparent, height: 66,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => x(12, FontWeight.w600, s.contains(WidgetState.selected) ? t.blue : t.ink3)),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: s.contains(WidgetState.selected) ? t.blue : t.ink3)),
    ),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
      shape: r6, minimumSize: const Size(64, 46), textStyle: x(15, FontWeight.w600), backgroundColor: t.blue,
      foregroundColor: scheme.onPrimary,
    )),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(
      shape: r6, minimumSize: const Size(64, 46), textStyle: x(15, FontWeight.w500), foregroundColor: t.ink,
      side: BorderSide(color: t.lineStrong),
    )),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(shape: r6, textStyle: x(14.5, FontWeight.w600), foregroundColor: t.blue)),
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: t.surface, isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: t.lineStrong)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: t.lineStrong)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: t.blue, width: 2)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: t.red)),
      labelStyle: x(14.5, FontWeight.w500, t.ink2), hintStyle: x(14.5, FontWeight.w400, t.ink3), helperStyle: x(12, FontWeight.w400, t.ink3),
    ),
    chipTheme: ChipThemeData(backgroundColor: t.surface3, selectedColor: t.blueSoft, side: BorderSide.none, labelStyle: x(13, FontWeight.w500)),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating, backgroundColor: t.ink, contentTextStyle: x(14, FontWeight.w500, t.bg),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: t.surface, surfaceTintColor: Colors.transparent, showDragHandle: true),
    dialogTheme: DialogThemeData(backgroundColor: t.surface, surfaceTintColor: Colors.transparent),
    listTileTheme: ListTileThemeData(iconColor: t.ink2, titleTextStyle: x(15, FontWeight.w600), subtitleTextStyle: x(13, FontWeight.w400, t.ink3)),
    segmentedButtonTheme: SegmentedButtonThemeData(style: ButtonStyle(
      textStyle: WidgetStatePropertyAll(x(13.5, FontWeight.w600)),
      shape: WidgetStatePropertyAll(r6),
    )),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: t.blue, linearTrackColor: t.surface3),
  );
}
