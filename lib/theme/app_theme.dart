import '../theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The looks a user can choose in Settings.
enum AppLook { light, dark, neon }

class _Palette {
  final Brightness brightness;
  final Color primary, onPrimary, accent, heading, tint, surface, card;
  final Color ink, muted, fieldFill, border, glow;
  final List<Color> backdrop;
  final List<Color> hero;

  const _Palette({
    required this.brightness,
    required this.primary,
    required this.onPrimary,
    required this.accent,
    required this.heading,
    required this.tint,
    required this.surface,
    required this.card,
    required this.ink,
    required this.muted,
    required this.fieldFill,
    required this.border,
    required this.glow,
    required this.backdrop,
    required this.hero,
  });
}

const _palettes = {
  AppLook.light: _Palette(
    brightness: Brightness.light,
    primary: Color(0xFF1E7B54),
    onPrimary: Colors.white,
    accent: Color(0xFFF2A93B),
    heading: Color(0xFF123A2B),
    tint: Color(0xFFDDF2E6),
    surface: Color(0xFFF1F8F3),
    card: Colors.white,
    ink: Color(0xFF1B2B24),
    muted: Color(0xFF62756B),
    fieldFill: Color(0xFFF7FBF8),
    border: Color(0xFFCFE6D8),
    glow: Color(0x331E7B54),
    backdrop: [Color(0xFFDDF4E6), Color(0xFFF4FAF6), Color(0xFFFFF1D6)],
    hero: [Color(0xFF0F5C3F), Color(0xFF2FA672)],
  ),
  AppLook.dark: _Palette(
    brightness: Brightness.dark,
    primary: Color(0xFF3DDC97),
    onPrimary: Color(0xFF06231A),
    accent: Color(0xFFF5C451),
    heading: Color(0xFFE8F6EE),
    tint: Color(0xFF1D3328),
    surface: Color(0xFF0C1411),
    card: Color(0xFF16231D),
    ink: Color(0xFFE6F1EA),
    muted: Color(0xFF93A99D),
    fieldFill: Color(0xFF111C17),
    border: Color(0xFF28402F),
    glow: Color(0x333DDC97),
    backdrop: [Color(0xFF0C1411), Color(0xFF12241C), Color(0xFF0C1411)],
    hero: [Color(0xFF14513A), Color(0xFF1C8A61)],
  ),
  AppLook.neon: _Palette(
    brightness: Brightness.dark,
    primary: Color(0xFF00F0D0),
    onPrimary: Color(0xFF04141A),
    accent: Color(0xFFFF3CAC),
    heading: Color(0xFFFFFFFF),
    tint: Color(0xFF1B1840),
    surface: Color(0xFF07061A),
    card: Color(0xFF120F2E),
    ink: Color(0xFFF1EEFF),
    muted: Color(0xFF9A94C9),
    fieldFill: Color(0xFF0E0B26),
    border: Color(0xFF3A2F80),
    glow: Color(0x6600F0D0),
    backdrop: [Color(0xFF07061A), Color(0xFF1A1040), Color(0xFF06141F)],
    hero: [Color(0xFF5B2BD9), Color(0xFFFF3CAC)],
  ),
};

/// Colours of the chosen look. Every screen reads from here, so changing the
/// look restyles the whole app.
class AppColors {
  AppColors._();

  static AppLook look = AppLook.light;
  static _Palette get _p => _palettes[look]!;

  static Color get primary => _p.primary;
  static Color get onPrimary => _p.onPrimary;
  static Color get accent => _p.accent;

  /// Titles and strong text.
  static Color get primaryDark => _p.heading;
  static Color get tint => _p.tint;
  static Color get surface => _p.surface;
  static Color get card => _p.card;
  static Color get ink => _p.ink;
  static Color get muted => _p.muted;
  static Color get fieldFill => _p.fieldFill;
  static Color get border => _p.border;
  static Color get glow => _p.glow;
  static bool get isDark => _p.brightness == Brightness.dark;
  static List<Color> get backdrop => _p.backdrop;
  static List<Color> get hero => _p.hero;
}

/// Remembers the chosen look and tells the app to redraw.
class LookController {
  LookController._();
  static final notifier = ValueNotifier<AppLook>(AppLook.light);
  static const _key = 'app_look';

  static Future<void> load() async {
    final saved = (await SharedPreferences.getInstance()).getString(_key);
    final look = AppLook.values.firstWhere(
      (l) => l.name == saved,
      orElse: () => AppLook.light,
    );
    AppColors.look = look;
    notifier.value = look;
  }

  static Future<void> set(AppLook look) async {
    AppColors.look = look;
    notifier.value = look;
    (await SharedPreferences.getInstance()).setString(_key, look.name);
  }
}

/// Defaults for every widget that does not set its own style.
ThemeData buildAppTheme() {
  final p = _palettes[AppLook.values.firstWhere((l) => l == AppColors.look)]!;
  final scheme = ColorScheme.fromSeed(
    seedColor: p.primary,
    brightness: p.brightness,
  ).copyWith(
    primary: p.primary,
    onPrimary: p.onPrimary,
    secondary: p.accent,
    surface: p.card,
    onSurface: p.ink,
    surfaceTint: Colors.transparent,
  );

  OutlineInputBorder field(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: color, width: width),
      );

  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(18),
  );
  final base = ThemeData(brightness: p.brightness).textTheme.apply(
    bodyColor: p.ink,
    displayColor: p.ink,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: p.brightness,
    colorScheme: scheme,
    primaryColor: p.primary,
    scaffoldBackgroundColor: p.surface,
    canvasColor: p.card,
    cardColor: p.card,
    dividerColor: p.border,
    textTheme: base,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
      },
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: p.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: p.heading,
        fontSize: 20,
        fontWeight: FontWeight.w800,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.fieldFill,
      hintStyle: TextStyle(color: p.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
      border: field(p.border),
      enabledBorder: field(p.border),
      focusedBorder: field(p.primary, 1.8),
      errorBorder: field(Colors.redAccent),
      focusedErrorBorder: field(Colors.redAccent, 1.4),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: p.primary,
        foregroundColor: p.onPrimary,
        elevation: 0,
        shape: buttonShape,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.primary,
        foregroundColor: p.onPrimary,
        shape: buttonShape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.primary,
        side: BorderSide(color: p.border),
        shape: buttonShape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: p.primary),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: p.card,
      selectedColor: p.primary,
      side: BorderSide(color: p.border),
      labelStyle: TextStyle(color: p.ink),
      secondaryLabelStyle: TextStyle(color: p.onPrimary),
      checkmarkColor: p.onPrimary,
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: p.primary,
      unselectedLabelColor: p.muted,
      indicatorColor: p.primary,
      dividerColor: p.border,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: p.primary,
      foregroundColor: p.onPrimary,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: p.card),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.isDarkSnack,
      contentTextStyle: const TextStyle(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    listTileTheme: ListTileThemeData(iconColor: p.primary, textColor: p.ink),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.primary : null,
      ),
    ),
  );
}

extension on _Palette {
  Color get isDarkSnack => const Color(0xFF1F2A25);
}

/// Deep backdrop behind the gold logo on the welcome and sign-in screens.
const brandBackdrop = BoxDecoration(
  gradient: RadialGradient(
    center: Alignment(0, -0.35),
    radius: 1.1,
    colors: [Color(0xFF1F4F3D), Color(0xFF0B1C15)],
  ),
);
