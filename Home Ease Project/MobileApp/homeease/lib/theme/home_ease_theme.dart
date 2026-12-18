import 'package:flutter/material.dart';

/// HomeEase design system — dark, editorial, one coral accent.
///
/// Palette sampled from the VibeMove reference: charcoal surfaces, a single
/// coral call-to-action colour, and deep pine / teal / blue / plum card fills
/// used for hero and picker cards. Headings use the Fraunces serif (with
/// italics for emphasis); UI text uses Inter. Urdu falls back to Noto
/// Nastaliq Urdu.
class HomeEaseTheme {
  // ---------------------------------------------------------------------------
  // Core palette
  // ---------------------------------------------------------------------------
  static const Color ink = Color(0xFF1E1F24); // screen background
  static const Color charcoal = Color(0xFF292A2F); // cards, tiles, nav bar
  static const Color surfaceHigh = Color(0xFF34353B); // chips, small buttons
  static const Color hairline = Color(0xFF3A3B41); // borders, dividers
  static const Color coral = Color(0xFFF3664E); // the one accent
  static const Color coralDeep = Color(0xFFD9503A); // pressed coral
  static const Color pine = Color(0xFF3F5D50); // hero cards
  static const Color teal = Color(0xFF3C5D56);
  static const Color blue = Color(0xFF2D5490);
  static const Color plum = Color(0xFF813C87);
  static const Color sun = Color(0xFFF2A516); // mascots, ratings
  static const Color onDark = Color(0xFFF4F4F5); // primary text
  static const Color onDarkMuted = Color(0xFFA1A1AA); // secondary text

  /// Card colours for the "What does your home need?" picker, in order.
  static const Color rust = Color(0xFF8A3B32);
  static const List<Color> pickerPalette = [pine, teal, blue, plum, rust];

  // ---------------------------------------------------------------------------
  // Semantic tokens (names kept from the previous theme so every screen
  // restyles from here)
  // ---------------------------------------------------------------------------
  static const Color background = ink;
  static const Color surface = charcoal;
  static const Color card = surfaceHigh;
  static const Color cardDark = hairline;
  static const Color brand = coral;
  static const Color brandSoft = Color(0xFF8FBFA8); // light pine accent
  static const Color pineTeal = pine;
  static const Color forestDark = Color(0xFF2F4A3F);
  static const Color mintSoft = Color(0xFF3A2C2A); // coral-tinted wash for icon badges
  static const Color text = onDark;
  static const Color muted = onDarkMuted;
  static const Color white = Colors.white;

  static const Color primary = brand;
  static const Color primaryDark = coralDeep;
  static const Color primaryLight = mintSoft;
  static const Color secondary = brandSoft;
  static const Color accentLight = mintSoft;
  static const Color textPrimary = text;
  static const Color textSecondary = muted;
  static const Color outline = hairline;
  static const Color cardBackground = surface;

  // Status colours tuned for contrast on dark surfaces.
  static const Color statusVerified = Color(0xFF34C38F);
  static const Color statusAccepted = statusVerified;
  static const Color statusCompleted = statusVerified;
  static const Color statusPending = Color(0xFFF5B83D);
  static const Color statusPendingText = Color(0xFFF5B83D);
  static const Color statusConflict = Color(0xFFE5484D);
  static const Color statusCancelled = onDarkMuted;
  static const Color statusInfo = Color(0xFF5B9BE6);
  static const Color starRating = sun;

  // Kept for code that still refers to the old dark tokens.
  static const Color backgroundDark = ink;
  static const Color surfaceDark = charcoal;
  static const Color cardDarkSurface = charcoal;
  static const Color outlineDark = hairline;
  static const Color textDark = onDark;
  static const Color mutedDark = onDarkMuted;
  static const Color accentDark = pine;

  /// Maps a fill colour written for the old light theme onto the dark
  /// palette: white / near-white fills become [surface], other light tints
  /// become [surfaceHigh]; dark or saturated colours are kept.
  static Color onSurfaceFill(Color c) {
    if (c.a < 0.99) return c;
    final lum = c.computeLuminance();
    if (lum > 0.85) return surface;
    if (lum > 0.6) return surfaceHigh;
    return c;
  }

  // ---------------------------------------------------------------------------
  // Typography
  // ---------------------------------------------------------------------------
  static const String serifFamily = 'Fraunces';
  static const String sansFamily = 'Inter';
  static const List<String> fontFallback = ['NotoNastaliqUrdu'];

  /// Editorial serif style for headings. Use [italic] for emphasised words.
  static TextStyle serif({
    double size = 24,
    FontWeight weight = FontWeight.w400,
    bool italic = false,
    Color color = onDark,
    double height = 1.15,
  }) {
    return TextStyle(
      fontFamily: serifFamily,
      fontFamilyFallback: fontFallback,
      fontSize: size,
      fontWeight: weight,
      fontStyle: italic ? FontStyle.italic : FontStyle.normal,
      color: color,
      height: height,
      letterSpacing: -0.3,
    );
  }

  // ---------------------------------------------------------------------------
  // Shape & motion
  // ---------------------------------------------------------------------------
  /// Corner radii. Every rounded shape in the app uses one of these.
  static const double radiusSmall = 10; // inputs, small buttons, badges
  static const double radiusTile = 16; // tiles, list rows, chips
  static const double radiusCard = 20; // cards
  static const double radiusSheet = 24; // bottom sheets and dialogs
  static const double radiusPill = 999; // pills and round buttons

  static const Duration animFast = Duration(milliseconds: 150);
  static const Duration animNormal = Duration(milliseconds: 250);
  static const Duration animSlow = Duration(milliseconds: 400);
  static const Duration animPicker = Duration(milliseconds: 450);
  static const Duration staggerStep = Duration(milliseconds: 40);

  static const Curve curveDefault = Curves.easeOutCubic;
  static const Curve curveSpring = Curves.easeOutBack;
  static const Curve curveEase = Curves.easeInOut;
  static const Curve curveEmphasized = Curves.easeOutQuart;

  // Shadows are subtle on dark: depth comes from tonal surfaces.
  static List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.18),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ];

  static List<BoxShadow> get elevatedShadow => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.32),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
      ];

  static List<BoxShadow> get mintGlow => [
        BoxShadow(
          color: coral.withValues(alpha: 0.30),
          blurRadius: 14,
          offset: const Offset(0, 4),
        ),
      ];

  static List<BoxShadow> get brandGlow => [
        BoxShadow(
          color: coral.withValues(alpha: 0.35),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ];

  // ---------------------------------------------------------------------------
  // ThemeData (dark only)
  // ---------------------------------------------------------------------------
  static ThemeData get theme => darkTheme;

  static ThemeData get darkTheme {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: sansFamily,
      fontFamilyFallback: fontFallback,
      scaffoldBackgroundColor: background,
      colorScheme: const ColorScheme.dark(
        primary: coral,
        onPrimary: white,
        secondary: pine,
        onSecondary: onDark,
        tertiary: sun,
        surface: charcoal,
        onSurface: onDark,
        surfaceContainerHighest: surfaceHigh,
        outline: hairline,
        error: statusConflict,
        onError: white,
      ),
    );

    TextStyle sans(double size, FontWeight w, Color c, {double height = 1.4, double ls = 0}) =>
        TextStyle(
          fontFamily: sansFamily,
          fontFamilyFallback: fontFallback,
          fontSize: size,
          fontWeight: w,
          color: c,
          height: height,
          letterSpacing: ls,
        );

    final pillShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusPill));
    const buttonText = TextStyle(
      fontFamily: sansFamily,
      fontFamilyFallback: fontFallback,
      fontWeight: FontWeight.w600,
      fontSize: 16,
    );

    OutlineInputBorder field(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusTile),
          borderSide: BorderSide(color: c, width: w),
        );

    return base.copyWith(
      textTheme: base.textTheme.copyWith(
        displayLarge: serif(size: 44, height: 1.05),
        displayMedium: serif(size: 36, height: 1.08),
        displaySmall: serif(size: 30, height: 1.1),
        headlineLarge: serif(size: 30, height: 1.12),
        headlineMedium: serif(size: 26, height: 1.15),
        headlineSmall: serif(size: 22, height: 1.2),
        titleLarge: serif(size: 20, height: 1.2),
        titleMedium: sans(16, FontWeight.w600, onDark),
        titleSmall: sans(14, FontWeight.w600, onDark),
        bodyLarge: sans(15, FontWeight.w400, onDark, height: 1.5),
        bodyMedium: sans(14, FontWeight.w400, onDarkMuted, height: 1.45),
        bodySmall: sans(12, FontWeight.w400, onDarkMuted, height: 1.35),
        labelLarge: sans(15, FontWeight.w600, onDark),
        labelMedium: sans(13, FontWeight.w500, onDark),
        labelSmall: sans(11, FontWeight.w500, onDarkMuted, ls: 0.2),
      ),
      iconTheme: const IconThemeData(color: onDark),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: onDark,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: serif(size: 20),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.transparent,
        selectedColor: coral,
        disabledColor: surfaceHigh,
        labelStyle: sans(13, FontWeight.w500, onDark),
        secondaryLabelStyle: sans(13, FontWeight.w600, white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        side: const BorderSide(color: hairline, width: 1),
        checkmarkColor: white,
      ),
      dividerTheme: const DividerThemeData(color: hairline, thickness: 1, space: 20),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusCard)),
      ),
      listTileTheme: const ListTileThemeData(iconColor: onDark, textColor: onDark),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: surfaceHigh,
        contentTextStyle: sans(14, FontWeight.w500, onDark),
        actionTextColor: coral,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusTile)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: serif(size: 22),
        contentTextStyle: sans(14, FontWeight.w400, onDarkMuted, height: 1.45),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        showDragHandle: false,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: coral,
          foregroundColor: white,
          disabledBackgroundColor: surfaceHigh,
          disabledForegroundColor: onDarkMuted,
          elevation: 0,
          minimumSize: const Size(double.infinity, 52),
          shape: pillShape,
          textStyle: buttonText,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: coral,
          foregroundColor: white,
          disabledBackgroundColor: surfaceHigh,
          disabledForegroundColor: onDarkMuted,
          minimumSize: const Size(double.infinity, 52),
          shape: pillShape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: onDark,
          side: const BorderSide(color: hairline),
          minimumSize: const Size(0, 48),
          shape: pillShape,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: onDark,
          minimumSize: const Size(48, 48),
          textStyle: sans(14, FontWeight.w500, onDark),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: coral,
        foregroundColor: white,
        shape: CircleBorder(),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: coral,
        linearTrackColor: surfaceHigh,
        circularTrackColor: surfaceHigh,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? white : onDarkMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? coral : surfaceHigh,
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: onDark,
        unselectedLabelColor: onDarkMuted,
        indicatorColor: coral,
        dividerColor: hairline,
        labelStyle: sans(14, FontWeight.w600, onDark),
        unselectedLabelStyle: sans(14, FontWeight.w500, onDarkMuted),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: surface,
        selectedItemColor: coral,
        unselectedItemColor: onDarkMuted,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        hintStyle: sans(14, FontWeight.w400, onDarkMuted),
        labelStyle: sans(14, FontWeight.w400, onDarkMuted),
        prefixIconColor: onDarkMuted,
        suffixIconColor: onDarkMuted,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        border: field(Colors.transparent),
        enabledBorder: field(Colors.transparent),
        focusedBorder: field(coral, 1.5),
        errorBorder: field(statusConflict),
        focusedErrorBorder: field(statusConflict, 1.5),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: surface,
        dialBackgroundColor: surfaceHigh,
        hourMinuteColor: surfaceHigh,
        dayPeriodColor: surfaceHigh,
      ),
      datePickerTheme: const DatePickerThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
      ),
    );
  }
}
