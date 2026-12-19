import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Fonts bundled in assets/fonts (SIL Open Font License).
const pixelDisplay = 'PressStart2P'; // headings, buttons, badges
const pixelBody = 'PixelifySans'; // everything else

/// GottaGo's two looks, taken from the Throne Builder design.
class Palette {
  const Palette({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.ink,
    required this.text,
    required this.muted,
    required this.border,
    required this.shadow,
  });

  final Brightness brightness;
  final Color background; // page
  final Color surface; // panels
  final Color surfaceAlt; // inset panels, unselected chips
  final Color ink; // text on gold/coloured buttons
  final Color text;
  final Color muted;
  final Color border;
  final Color shadow;

  static const gold = Color(0xFFF2C14E);
  static const goldBright = Color(0xFFFFE27A);
  static const water = Color(0xFF4AA3DF);
  static const mint = Color(0xFFB8E6C9);
  static const lavender = Color(0xFF8890B0);
  static const danger = Color(0xFFE05A5A);
  static const good = Color(0xFF3FB27F);

  /// Porcelain White — light mode.
  static const porcelain = Palette(
    brightness: Brightness.light,
    background: Color(0xFFF7F7F2),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFECEBE3),
    ink: Color(0xFF1A1C2C),
    text: Color(0xFF1A1C2C),
    muted: Color(0xFF5B6070),
    border: Color(0xFF1A1C2C),
    shadow: Color(0xFF1A1C2C),
  );

  /// Onyx Black — dark mode.
  static const onyx = Palette(
    brightness: Brightness.dark,
    background: Color(0xFF0E0F14),
    surface: Color(0xFF191A22),
    surfaceAlt: Color(0xFF242633),
    ink: Color(0xFF1A1C2C),
    text: Color(0xFFF4EFE2),
    muted: Color(0xFFA6ACC2),
    border: Color(0xFF000000),
    shadow: Color(0xFF000000),
  );

  static Palette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? onyx : porcelain;
}

ThemeData buildTheme(Palette p) {
  final scheme = ColorScheme(
    brightness: p.brightness,
    primary: Palette.gold,
    onPrimary: p.ink,
    primaryContainer: Palette.gold.withValues(alpha: 0.25),
    onPrimaryContainer: p.text,
    secondary: Palette.water,
    onSecondary: p.ink,
    secondaryContainer: Palette.water.withValues(alpha: 0.22),
    onSecondaryContainer: p.text,
    tertiary: Palette.gold,
    onTertiary: p.ink,
    tertiaryContainer: Palette.gold.withValues(alpha: 0.30),
    onTertiaryContainer: p.text,
    error: Palette.danger,
    onError: p.ink,
    surface: p.surface,
    onSurface: p.text,
    onSurfaceVariant: p.muted,
    surfaceContainerLowest: p.background,
    surfaceContainerLow: p.surface,
    surfaceContainer: p.surface,
    surfaceContainerHigh: p.surfaceAlt,
    surfaceContainerHighest: p.surfaceAlt,
    outline: p.border,
    outlineVariant: p.muted.withValues(alpha: 0.5),
    shadow: p.shadow,
    inverseSurface: p.text,
    onInverseSurface: p.background,
  );

  final side = BorderSide(color: p.border, width: 3);
  final square = RoundedRectangleBorder(side: side, borderRadius: BorderRadius.zero);
  const display = TextStyle(fontFamily: pixelDisplay, height: 1.4);

  TextStyle body(double size, [FontWeight w = FontWeight.w400]) =>
      TextStyle(fontFamily: pixelBody, fontSize: size, fontWeight: w, color: p.text, height: 1.25);

  final textTheme = TextTheme(
    displayLarge: display.copyWith(fontSize: 28, color: p.text),
    displayMedium: display.copyWith(fontSize: 24, color: p.text),
    displaySmall: display.copyWith(fontSize: 20, color: p.text),
    headlineLarge: display.copyWith(fontSize: 18, color: p.text),
    headlineMedium: display.copyWith(fontSize: 16, color: p.text),
    headlineSmall: display.copyWith(fontSize: 14, color: p.text),
    titleLarge: body(22, FontWeight.w600),
    titleMedium: body(18, FontWeight.w600),
    titleSmall: body(16, FontWeight.w600),
    bodyLarge: body(17),
    bodyMedium: body(16),
    bodySmall: body(14).copyWith(color: p.muted),
    labelLarge: body(16, FontWeight.w600),
    labelMedium: body(14, FontWeight.w600),
    labelSmall: display.copyWith(fontSize: 8, color: p.text),
  );

  final buttonText = display.copyWith(fontSize: 10, letterSpacing: 0.5);

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.background,
    canvasColor: p.background,
    fontFamily: pixelBody,
    textTheme: textTheme,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Palette.gold.withValues(alpha: 0.15),
    dividerTheme: DividerThemeData(color: p.border.withValues(alpha: 0.35), thickness: 2, space: 2),
    appBarTheme: AppBarTheme(
      backgroundColor: p.surface,
      foregroundColor: p.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      shape: Border(bottom: side),
      titleTextStyle: display.copyWith(fontSize: 13, color: p.text),
    ),
    cardTheme: CardThemeData(
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: square,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.gold,
        foregroundColor: p.ink,
        disabledBackgroundColor: p.surfaceAlt,
        disabledForegroundColor: p.muted,
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        shape: RoundedRectangleBorder(side: BorderSide(color: p.border, width: 3)),
        textStyle: buttonText,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: p.surface,
        foregroundColor: p.text,
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        side: side,
        shape: const RoundedRectangleBorder(),
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.text,
        shape: const RoundedRectangleBorder(),
        textStyle: buttonText,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(shape: const RoundedRectangleBorder(), foregroundColor: p.text),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: Palette.gold,
      foregroundColor: p.ink,
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      shape: square,
      extendedTextStyle: buttonText,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface,
      labelStyle: body(15).copyWith(color: p.muted),
      floatingLabelStyle: body(15, FontWeight.w600),
      hintStyle: body(15).copyWith(color: p.muted),
      border: OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: side),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: side),
      focusedBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.zero, borderSide: BorderSide(color: Palette.gold, width: 3)),
      errorBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.zero, borderSide: BorderSide(color: Palette.danger, width: 3)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: p.surfaceAlt,
      selectedColor: Palette.gold,
      side: BorderSide(color: p.border, width: 2),
      shape: const RoundedRectangleBorder(),
      labelStyle: body(14, FontWeight.w600),
      secondaryLabelStyle: body(14, FontWeight.w600).copyWith(color: p.ink),
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: square,
      titleTextStyle: display.copyWith(fontSize: 13, color: p.text),
      contentTextStyle: body(16),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: Border(top: side),
      showDragHandle: false,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: square,
      textStyle: body(16),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.brightness == Brightness.dark ? Palette.gold : p.ink,
      contentTextStyle: body(15, FontWeight.w600)
          .copyWith(color: p.brightness == Brightness.dark ? p.ink : const Color(0xFFF4EFE2)),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(side: BorderSide(color: p.border, width: 3)),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: p.text,
      unselectedLabelColor: p.muted,
      labelStyle: buttonText,
      unselectedLabelStyle: buttonText,
      indicator: const UnderlineTabIndicator(borderSide: BorderSide(color: Palette.gold, width: 4)),
      dividerColor: Colors.transparent,
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: p.surfaceAlt,
        foregroundColor: p.text,
        selectedBackgroundColor: Palette.gold,
        selectedForegroundColor: p.ink,
        side: BorderSide(color: p.border, width: 3),
        shape: const RoundedRectangleBorder(),
        textStyle: buttonText,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.ink : p.muted),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Palette.gold : p.surfaceAlt),
      trackOutlineColor: WidgetStatePropertyAll(p.border),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: Palette.gold,
      linearTrackColor: p.surfaceAlt,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: p.text,
      titleTextStyle: body(17, FontWeight.w600),
      subtitleTextStyle: body(15).copyWith(color: p.muted),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: p.ink, border: Border.all(color: Palette.gold, width: 2)),
      textStyle: body(13).copyWith(color: const Color(0xFFF4EFE2)),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(p.muted.withValues(alpha: 0.6)),
      radius: Radius.zero,
    ),
  );
}

/// The player's light/dark choice, remembered on the device.
class ThemeController extends ValueNotifier<ThemeMode> {
  ThemeController() : super(ThemeMode.system);

  static const _key = 'theme_mode';

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      value = ThemeMode.values.firstWhere(
        (m) => m.name == prefs.getString(_key),
        orElse: () => ThemeMode.system,
      );
    } catch (e) {
      debugPrint('theme load failed: $e');
    }
  }

  Future<void> set(ThemeMode mode) async {
    value = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, mode.name);
    } catch (e) {
      debugPrint('theme save failed: $e');
    }
  }
}

final themeController = ThemeController();

/// A panel with the design's hard border and offset shadow.
class PixelBox extends StatelessWidget {
  const PixelBox({
    super.key,
    required this.child,
    this.color,
    this.padding = const EdgeInsets.all(14),
    this.shadow = true,
    this.borderColor,
  });

  final Widget child;
  final Color? color;
  final EdgeInsetsGeometry padding;
  final bool shadow;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? p.surface,
        border: Border.all(color: borderColor ?? p.border, width: 3),
        boxShadow: shadow ? [BoxShadow(color: p.shadow, offset: const Offset(5, 5))] : null,
      ),
      child: child,
    );
  }
}

/// Small square tag like the design's tier badges ("BASIC", "40 PTS").
class PixelTag extends StatelessWidget {
  const PixelTag(this.text, {super.key, this.color = Palette.mint, this.fontSize = 8});
  final String text;
  final Color color;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      decoration: BoxDecoration(color: color, border: Border.all(color: p.border, width: 2)),
      child: Text(text,
          style: TextStyle(fontFamily: pixelDisplay, fontSize: fontSize, color: p.ink, height: 1.2)),
    );
  }
}
