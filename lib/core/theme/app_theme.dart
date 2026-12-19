import 'package:flutter/material.dart';

import 'app_colors.dart';
import '../constants/app_constants.dart';

/// Builds the light + dark Material 3 themes for SpendSmart.
/// Uses bundled Plus Jakarta Sans (no google_fonts dependency).
/// Injects SpendSmartColors ThemeExtension for gradient + semantic tokens.
///
/// Every Material component is themed here so screens get consistent
/// sizes, radii and typography without per-widget styling.
class AppTheme {
  AppTheme._();

  static const _font = 'PlusJakartaSans';

  static ThemeData light() => _build(
    brightness: Brightness.light,
    background: AppColors.lightBackground,
    surface: AppColors.lightSurface,
    elevated: AppColors.lightSurfaceElevated,
    border: AppColors.lightBorder,
    divider: AppColors.lightDivider,
    text: AppColors.lightTextPrimary,
    textSecondary: AppColors.lightTextSecondary,
    textTertiary: AppColors.lightTextTertiary,
    extension: SpendSmartColors.light,
    selectedAlpha: 0.12,
    snackBg: AppColors.lightTextPrimary,
    snackText: Colors.white,
  );

  static ThemeData dark() => _build(
    brightness: Brightness.dark,
    background: AppColors.darkBackground,
    surface: AppColors.darkSurface,
    elevated: AppColors.darkSurfaceElevated,
    border: AppColors.darkBorder,
    divider: AppColors.darkDivider,
    text: AppColors.darkTextPrimary,
    textSecondary: AppColors.darkTextSecondary,
    textTertiary: AppColors.darkTextTertiary,
    extension: SpendSmartColors.dark,
    selectedAlpha: 0.28,
    snackBg: AppColors.darkSurfaceElevated,
    snackText: AppColors.darkTextPrimary,
  );

  // ── Full type scale: every slot uses Plus Jakarta Sans ──
  static TextTheme _textTheme(Color main, Color secondary) => TextTheme(
    displayLarge: TextStyle(
      fontSize: 48,
      fontWeight: FontWeight.w700,
      color: main,
      height: 1.1,
      letterSpacing: -1.0,
    ),
    displayMedium: TextStyle(
      fontSize: 40,
      fontWeight: FontWeight.w700,
      color: main,
      height: 1.15,
      letterSpacing: -0.8,
    ),
    displaySmall: TextStyle(
      fontSize: 34,
      fontWeight: FontWeight.w700,
      color: main,
      height: 1.15,
      letterSpacing: -0.6,
    ),
    headlineLarge: TextStyle(
      fontSize: 30,
      fontWeight: FontWeight.w700,
      color: main,
      height: 1.2,
      letterSpacing: -0.5,
    ),
    headlineMedium: TextStyle(
      fontSize: 26,
      fontWeight: FontWeight.w700,
      color: main,
      height: 1.2,
      letterSpacing: -0.4,
    ),
    headlineSmall: TextStyle(
      fontSize: 24,
      fontWeight: FontWeight.w700,
      color: main,
      height: 1.25,
      letterSpacing: -0.3,
    ),
    titleLarge: TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.w600,
      color: main,
      height: 1.25,
      letterSpacing: -0.3,
    ),
    titleMedium: TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      color: main,
      height: 1.35,
    ),
    titleSmall: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: main,
      height: 1.35,
    ),
    bodyLarge: TextStyle(fontSize: 16, color: main, height: 1.5),
    bodyMedium: TextStyle(fontSize: 14, color: main, height: 1.5),
    bodySmall: TextStyle(fontSize: 12, color: secondary, height: 1.4),
    labelLarge: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: main,
    ),
    labelMedium: TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: secondary,
    ),
    labelSmall: TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w500,
      color: secondary,
      letterSpacing: 0.2,
    ),
  );

  static ThemeData _build({
    required Brightness brightness,
    required Color background,
    required Color surface,
    required Color elevated,
    required Color border,
    required Color divider,
    required Color text,
    required Color textSecondary,
    required Color textTertiary,
    required SpendSmartColors extension,
    required double selectedAlpha,
    required Color snackBg,
    required Color snackText,
  }) {
    final isDark = brightness == Brightness.dark;
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppConstants.radiusButton),
    );
    const buttonText = TextStyle(
      fontFamily: _font,
      fontSize: 15,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.1,
    );
    const buttonSize = Size(64, 52);
    const buttonPadding = EdgeInsets.symmetric(horizontal: 20, vertical: 14);
    OutlineInputBorder field(Color c, double w) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppConstants.radiusField),
      borderSide: BorderSide(color: c, width: w),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: _font,
      scaffoldBackgroundColor: background,
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
      colorScheme:
          (isDark ? const ColorScheme.dark() : const ColorScheme.light())
              .copyWith(
                primary: AppColors.primaryIndigo,
                secondary: AppColors.blue,
                tertiary: AppColors.primaryPurple,
                surface: surface,
                surfaceContainerHighest: elevated,
                onPrimary: Colors.white,
                onSecondary: Colors.white,
                onSurface: text,
                onSurfaceVariant: textSecondary,
                outline: border,
                outlineVariant: divider,
                error: AppColors.danger,
                onError: Colors.white,
                surfaceTint: Colors.transparent,
              ),
      extensions: [extension],
      textTheme: _textTheme(text, textSecondary),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusCard),
          side: BorderSide(color: border, width: 1),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: AppConstants.space16,
        titleTextStyle: TextStyle(
          fontFamily: _font,
          color: text,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        hintStyle: TextStyle(color: textTertiary, fontSize: 14, height: 1.5),
        labelStyle: TextStyle(color: textSecondary, fontSize: 14),
        floatingLabelStyle: const TextStyle(
          color: AppColors.primaryIndigo,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        prefixIconColor: textSecondary,
        suffixIconColor: textSecondary,
        errorStyle: const TextStyle(
          color: AppColors.danger,
          fontSize: 12,
          height: 1.4,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: field(border, 1),
        enabledBorder: field(border, 1),
        focusedBorder: field(AppColors.primaryIndigo, 1.6),
        errorBorder: field(AppColors.danger, 1.2),
        focusedErrorBorder: field(AppColors.danger, 1.4),
        disabledBorder: field(border, 1),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primaryIndigo,
          foregroundColor: Colors.white,
          minimumSize: buttonSize,
          padding: buttonPadding,
          shape: buttonShape,
          textStyle: buttonText,
          elevation: 0,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryIndigo,
          foregroundColor: Colors.white,
          minimumSize: buttonSize,
          padding: buttonPadding,
          shape: buttonShape,
          textStyle: buttonText,
          elevation: 0,
          shadowColor: Colors.transparent,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: text,
          minimumSize: buttonSize,
          padding: buttonPadding,
          shape: buttonShape,
          textStyle: buttonText,
          side: BorderSide(color: border, width: 1.2),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primaryIndigo,
          shape: buttonShape,
          textStyle: buttonText.copyWith(fontSize: 14),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: text),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.primaryIndigo,
        foregroundColor: Colors.white,
        elevation: 2,
        highlightElevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusCard),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: textSecondary,
        textColor: text,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppConstants.space16,
        ),
        minVerticalPadding: AppConstants.space12,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusSmall),
        ),
        titleTextStyle: TextStyle(
          fontFamily: _font,
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: text,
        ),
        subtitleTextStyle: TextStyle(
          fontFamily: _font,
          fontSize: 13,
          color: textSecondary,
          height: 1.4,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.white : textTertiary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? AppColors.primaryIndigo
              : elevated,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.transparent : border,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? AppColors.primaryIndigo
              : Colors.transparent,
        ),
        side: BorderSide(color: border, width: 1.5),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? AppColors.primaryIndigo
              : textTertiary,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: AppColors.primaryIndigo,
        linearTrackColor: elevated,
        circularTrackColor: elevated,
        linearMinHeight: 6,
        borderRadius: BorderRadius.circular(AppConstants.radiusPill),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: AppColors.primaryIndigo,
        inactiveTrackColor: elevated,
        thumbColor: AppColors.primaryIndigo,
        overlayColor: AppColors.primaryIndigo.withValues(alpha: 0.12),
        trackHeight: 4,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: AppColors.primaryIndigo,
        unselectedLabelColor: textSecondary,
        indicatorColor: AppColors.primaryIndigo,
        dividerColor: Colors.transparent,
        labelStyle: const TextStyle(
          fontFamily: _font,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: const TextStyle(
          fontFamily: _font,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: AppColors.primaryIndigo.withValues(
            alpha: selectedAlpha,
          ),
          selectedForegroundColor: AppColors.primaryIndigo,
          side: BorderSide(color: border),
          shape: buttonShape,
          textStyle: const TextStyle(
            fontFamily: _font,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: AppColors.primaryIndigo.withValues(alpha: selectedAlpha),
        labelStyle: TextStyle(fontFamily: _font, fontSize: 14, color: text),
        brightness: brightness,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusChip),
          side: BorderSide(color: border),
        ),
      ),
      dividerTheme: DividerThemeData(color: divider, thickness: 1, space: 1),
      iconTheme: IconThemeData(color: text, size: 24),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: snackBg,
        contentTextStyle: TextStyle(
          fontFamily: _font,
          color: snackText,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        actionTextColor: AppColors.primaryIndigo,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusCard),
        ),
        elevation: 0,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        elevation: 0,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: TextStyle(
          fontFamily: _font,
          color: text,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: TextStyle(
          fontFamily: _font,
          color: textSecondary,
          fontSize: 14,
          height: 1.5,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: elevated,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.radiusCard),
          side: BorderSide(color: border),
        ),
        textStyle: TextStyle(fontFamily: _font, fontSize: 14, color: text),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: snackBg,
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: TextStyle(fontFamily: _font, fontSize: 12, color: snackText),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      scrollbarTheme: ScrollbarThemeData(
        radius: const Radius.circular(AppConstants.radiusPill),
        thickness: WidgetStateProperty.all(4),
        thumbColor: WidgetStateProperty.all(
          textTertiary.withValues(alpha: 0.5),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _FadeUpTransitionsBuilder(),
          TargetPlatform.iOS: _FadeUpTransitionsBuilder(),
        },
      ),
    );
  }
}

/// Premium page transition: fade + slide + scale (250ms, easeOutCubic).
class _FadeUpTransitionsBuilder extends PageTransitionsBuilder {
  const _FadeUpTransitionsBuilder();

  @override
  Widget buildTransitions<T extends Object?>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondary,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.06),
          end: Offset.zero,
        ).animate(curved),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.98, end: 1.0).animate(curved),
          alignment: Alignment.topCenter,
          child: child,
        ),
      ),
    );
  }
}
