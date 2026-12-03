import 'package:flutter/material.dart';

/// LSU brand colors plus the neutrals the app is built from. Keep color
/// choices here so the whole app stays consistent and one person can restyle
/// the app without touching every screen.
class LsuColors {
  static const Color purple = Color(0xFF461D7C);
  static const Color purpleDark = Color(0xFF32135A);
  static const Color gold = Color(0xFFFDD023);

  /// Page background: a faint lavender-grey so white cards lift off it.
  static const Color background = Color(0xFFF6F5F9);

  /// Fill for inputs, placeholders and quiet surfaces.
  static const Color surfaceMuted = Color(0xFFEFEDF4);

  /// Hairline borders on cards, inputs and dividers.
  static const Color outline = Color(0xFFE3E0EA);

  static const Color textPrimary = Color(0xFF1C1A22);
  static const Color textSecondary = Color(0xFF6B6777);
}

/// Spacing scale (4-pt grid). Use these instead of ad-hoc numbers so gaps stay
/// consistent from screen to screen.
class Gap {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

/// Corner radii, same idea as [Gap].
class Radii {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double pill = 999;
}

/// Screen-width breakpoints shared by every responsive layout.
class Breakpoints {
  /// Below this the app is in phone layout.
  static const double compact = 600;

  /// At and above this, detail pages switch to two columns.
  static const double expanded = 840;

  /// Content never grows wider than this; it centres on big monitors.
  static const double maxContentWidth = 1200;
}

/// The app-wide theme. TODO(team): add a dark theme variant.
ThemeData buildAppTheme() {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: LsuColors.purple,
    primary: LsuColors.purple,
    secondary: LsuColors.gold,
    onSecondary: LsuColors.purple,
    surface: Colors.white,
    onSurface: LsuColors.textPrimary,
    onSurfaceVariant: LsuColors.textSecondary,
    outline: LsuColors.outline,
    outlineVariant: LsuColors.outline,
  );

  final base = ThemeData(colorScheme: colorScheme, useMaterial3: true);

  // One type ramp for the whole app: tighter headings, readable body copy,
  // and slightly heavier labels so buttons and chips scan quickly.
  final textTheme = base.textTheme
      .copyWith(
        headlineSmall: base.textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
          height: 1.2,
        ),
        titleLarge: base.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        titleMedium: base.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        titleSmall: base.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
        ),
        bodyLarge: base.textTheme.bodyLarge?.copyWith(height: 1.5),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(height: 1.45),
        bodySmall: base.textTheme.bodySmall?.copyWith(
          color: LsuColors.textSecondary,
        ),
        labelLarge: base.textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      )
      .apply(
        bodyColor: LsuColors.textPrimary,
        displayColor: LsuColors.textPrimary,
      );

  final roundedMd = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(Radii.md),
  );
  const buttonSize = Size(64, 48);

  OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        borderSide: BorderSide(color: color, width: width),
      );

  return base.copyWith(
    textTheme: textTheme,
    scaffoldBackgroundColor: LsuColors.background,
    dividerTheme: const DividerThemeData(
      color: LsuColors.outline,
      thickness: 1,
      space: 1,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: LsuColors.purple,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: textTheme.titleLarge?.copyWith(color: Colors.white),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: LsuColors.gold,
      foregroundColor: LsuColors.purple,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.lg),
        side: const BorderSide(color: LsuColors.outline),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: LsuColors.purple,
        foregroundColor: Colors.white,
        minimumSize: buttonSize,
        shape: roundedMd,
        textStyle: textTheme.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: LsuColors.purple,
        minimumSize: buttonSize,
        shape: roundedMd,
        side: const BorderSide(color: LsuColors.purple, width: 1.2),
        textStyle: textTheme.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: LsuColors.purple,
        shape: roundedMd,
        textStyle: textTheme.labelLarge,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: Gap.lg,
        vertical: 14,
      ),
      border: inputBorder(LsuColors.outline),
      enabledBorder: inputBorder(LsuColors.outline),
      focusedBorder: inputBorder(LsuColors.purple, 1.6),
      errorBorder: inputBorder(colorScheme.error),
      focusedErrorBorder: inputBorder(colorScheme.error, 1.6),
      floatingLabelStyle: const TextStyle(color: LsuColors.purple),
    ),
    // Chips: white with a hairline when idle, solid purple with white text
    // when selected. Colors resolve per state so every chip type agrees.
    chipTheme: ChipThemeData(
      color: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? LsuColors.purple
            : Colors.white,
      ),
      checkmarkColor: Colors.white,
      deleteIconColor: LsuColors.textSecondary,
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.white
              : LsuColors.textPrimary,
        ),
      ),
      side: const BorderSide(color: LsuColors.outline),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: Gap.xs, vertical: 2),
      showCheckmark: false,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: LsuColors.textPrimary,
      shape: roundedMd,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: LsuColors.purple,
      linearTrackColor: LsuColors.surfaceMuted,
    ),
    listTileTheme: const ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: Gap.lg),
    ),
  );
}

/// Centres [child] and caps its width, so pages don't sprawl edge to edge on
/// tablets and desktop browsers.
class MaxWidth extends StatelessWidget {
  const MaxWidth({
    super.key,
    required this.child,
    this.maxWidth = Breakpoints.maxContentWidth,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      // Fill the capped width rather than shrink-wrapping the child.
      child: SizedBox(width: double.infinity, child: child),
    ),
  );
}
