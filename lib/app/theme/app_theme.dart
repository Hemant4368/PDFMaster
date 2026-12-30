import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

@immutable
class PdflyColors extends ThemeExtension<PdflyColors> {
  const PdflyColors({
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.surfaceHigh,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.primary,
    required this.primarySoft,
    required this.onPrimary,
    required this.navBackground,
    required this.navSelectedPill,
    required this.premiumStart,
    required this.premiumEnd,
    required this.onPremium,
    required this.success,
    required this.successSoft,
    required this.danger,
    required this.dangerSoft,
    required this.inputFill,
    required this.scrim,
    required this.brandInk,
  });

  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color surfaceHigh;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color primary;
  final Color primarySoft;
  final Color onPrimary;
  final Color navBackground;
  final Color navSelectedPill;
  final Color premiumStart;
  final Color premiumEnd;
  final Color onPremium;
  final Color success;
  final Color successSoft;
  final Color danger;
  final Color dangerSoft;
  final Color inputFill;
  final Color scrim;
  final Color brandInk;

  static const light = PdflyColors(
    background: Color(0xFFF7F7FA),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF1F2F6),
    surfaceHigh: Color(0xFFE9EBF1),
    border: Color(0xFFE4E6ED),
    textPrimary: Color(0xFF1B1D22),
    textSecondary: Color(0xFF6B7280),
    textTertiary: Color(0xFF9AA1AE),
    primary: Color(0xFFFF5F57),
    primarySoft: Color(0xFFFFE6E3),
    onPrimary: Color(0xFFFFFFFF),
    navBackground: Color(0xFFFFFFFF),
    navSelectedPill: Color(0xFFFFDAD5),
    premiumStart: Color(0xFFFFE08A),
    premiumEnd: Color(0xFFFFC84A),
    onPremium: Color(0xFF2B2100),
    success: Color(0xFF2FA36B),
    successSoft: Color(0xFFE0F4E9),
    danger: Color(0xFFE5484D),
    dangerSoft: Color(0xFFFFE5E6),
    inputFill: Color(0xFFF3F4F8),
    scrim: Color(0x99000000),
    brandInk: Color(0xFFFF5F57),
  );

  static const dark = PdflyColors(
    background: Color(0xFF17181C),
    surface: Color(0xFF22242C),
    surfaceAlt: Color(0xFF1D1F26),
    surfaceHigh: Color(0xFF2C2F3A),
    border: Color(0xFF2F323D),
    textPrimary: Color(0xFFF6F7F9),
    textSecondary: Color(0xFFA6ACBA),
    textTertiary: Color(0xFF7A8090),
    primary: Color(0xFFFF665C),
    primarySoft: Color(0xFFFFE1DD),
    onPrimary: Color(0xFFFFFFFF),
    navBackground: Color(0xFF1B1C21),
    navSelectedPill: Color(0xFFF8D7D2),
    premiumStart: Color(0xFFFFE08A),
    premiumEnd: Color(0xFFFFC84A),
    onPremium: Color(0xFF2B2100),
    success: Color(0xFF49C085),
    successSoft: Color(0xFF1F3A2E),
    danger: Color(0xFFFF6B6E),
    dangerSoft: Color(0xFF3A2224),
    inputFill: Color(0xFF1C1E25),
    scrim: Color(0xB3000000),
    brandInk: Color(0xFFFF665C),
  );

  @override
  PdflyColors copyWith({
    Color? background,
    Color? surface,
    Color? surfaceAlt,
    Color? surfaceHigh,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? primary,
    Color? primarySoft,
    Color? onPrimary,
    Color? navBackground,
    Color? navSelectedPill,
    Color? premiumStart,
    Color? premiumEnd,
    Color? onPremium,
    Color? success,
    Color? successSoft,
    Color? danger,
    Color? dangerSoft,
    Color? inputFill,
    Color? scrim,
    Color? brandInk,
  }) {
    return PdflyColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      surfaceHigh: surfaceHigh ?? this.surfaceHigh,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      primary: primary ?? this.primary,
      primarySoft: primarySoft ?? this.primarySoft,
      onPrimary: onPrimary ?? this.onPrimary,
      navBackground: navBackground ?? this.navBackground,
      navSelectedPill: navSelectedPill ?? this.navSelectedPill,
      premiumStart: premiumStart ?? this.premiumStart,
      premiumEnd: premiumEnd ?? this.premiumEnd,
      onPremium: onPremium ?? this.onPremium,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      inputFill: inputFill ?? this.inputFill,
      scrim: scrim ?? this.scrim,
      brandInk: brandInk ?? this.brandInk,
    );
  }

  @override
  PdflyColors lerp(ThemeExtension<PdflyColors>? other, double t) {
    if (other is! PdflyColors) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t) ?? a;
    return PdflyColors(
      background: c(background, other.background),
      surface: c(surface, other.surface),
      surfaceAlt: c(surfaceAlt, other.surfaceAlt),
      surfaceHigh: c(surfaceHigh, other.surfaceHigh),
      border: c(border, other.border),
      textPrimary: c(textPrimary, other.textPrimary),
      textSecondary: c(textSecondary, other.textSecondary),
      textTertiary: c(textTertiary, other.textTertiary),
      primary: c(primary, other.primary),
      primarySoft: c(primarySoft, other.primarySoft),
      onPrimary: c(onPrimary, other.onPrimary),
      navBackground: c(navBackground, other.navBackground),
      navSelectedPill: c(navSelectedPill, other.navSelectedPill),
      premiumStart: c(premiumStart, other.premiumStart),
      premiumEnd: c(premiumEnd, other.premiumEnd),
      onPremium: c(onPremium, other.onPremium),
      success: c(success, other.success),
      successSoft: c(successSoft, other.successSoft),
      danger: c(danger, other.danger),
      dangerSoft: c(dangerSoft, other.dangerSoft),
      inputFill: c(inputFill, other.inputFill),
      scrim: c(scrim, other.scrim),
      brandInk: c(brandInk, other.brandInk),
    );
  }
}

class AppRadii {
  static const double card = 20;
  static const double tile = 18;
  static const double control = 14;
  static const double button = 28;
  static const double sheet = 28;
  static const double chip = 24;
  static const double small = 10;
}

class AppSpacing {
  static const double page = 18;
  static const double gap = 12;
  static const double gapSmall = 8;
  static const double gapLarge = 20;
}

extension PdflyContextX on BuildContext {
  PdflyColors get colors => Theme.of(this).extension<PdflyColors>()!;
  TextTheme get texts => Theme.of(this).textTheme;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

class AppTheme {
  static ThemeData light() => _base(Brightness.light, PdflyColors.light);
  static ThemeData dark() => _base(Brightness.dark, PdflyColors.dark);

  static ThemeData _base(Brightness brightness, PdflyColors c) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: c.primary,
      onPrimary: c.onPrimary,
      secondary: c.primary,
      onSecondary: c.onPrimary,
      error: c.danger,
      onError: Colors.white,
      surface: c.surface,
      onSurface: c.textPrimary,
      surfaceContainerHighest: c.surfaceHigh,
      outline: c.border,
      outlineVariant: c.border,
    );
    final textTheme = TextTheme(
      displaySmall: TextStyle(
        fontFamily: 'Inter',
        fontSize: 32,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
        color: c.textPrimary,
      ),
      headlineMedium: TextStyle(
        fontFamily: 'Inter',
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        color: c.textPrimary,
      ),
      headlineSmall: TextStyle(
        fontFamily: 'Inter',
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: c.textPrimary,
      ),
      titleLarge: TextStyle(
        fontFamily: 'Inter',
        fontSize: 17,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: c.textPrimary,
      ),
      titleMedium: TextStyle(
        fontFamily: 'Inter',
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: c.textPrimary,
      ),
      titleSmall: TextStyle(
        fontFamily: 'Inter',
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: c.textPrimary,
      ),
      bodyLarge: TextStyle(
        fontFamily: 'Inter',
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: c.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontFamily: 'Inter',
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: c.textPrimary,
      ),
      bodySmall: TextStyle(
        fontFamily: 'Inter',
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.35,
        color: c.textSecondary,
      ),
      labelLarge: TextStyle(
        fontFamily: 'Inter',
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: c.textPrimary,
      ),
      labelMedium: TextStyle(
        fontFamily: 'Inter',
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: c.textSecondary,
      ),
      labelSmall: TextStyle(
        fontFamily: 'Inter',
        fontSize: 10.5,
        fontWeight: FontWeight.w500,
        color: c.textSecondary,
      ),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: 'Inter',
      colorScheme: scheme,
      scaffoldBackgroundColor: c.background,
      canvasColor: c.background,
      splashFactory: InkSparkle.splashFactory,
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      dividerColor: c.border,
      appBarTheme: AppBarTheme(
        backgroundColor: c.background,
        foregroundColor: c.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: textTheme.titleLarge,
        systemOverlayStyle: brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
      ),
      iconTheme: IconThemeData(color: c.textPrimary, size: 24),
      dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.inputFill,
        hintStyle: textTheme.bodyMedium?.copyWith(color: c.textTertiary),
        labelStyle: textTheme.bodyMedium?.copyWith(color: c.textSecondary),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          borderSide: BorderSide(color: c.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          borderSide: BorderSide(color: c.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          borderSide: BorderSide(color: c.danger),
        ),
        errorStyle: textTheme.bodySmall?.copyWith(color: c.danger),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.primary,
          foregroundColor: c.onPrimary,
          disabledBackgroundColor: c.primary.withValues(alpha: 0.28),
          disabledForegroundColor: c.onPrimary.withValues(alpha: 0.75),
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.button),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.textPrimary,
          side: BorderSide(color: c.border, width: 1.2),
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.button),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.primary,
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.surface,
        selectedColor: c.primarySoft,
        side: BorderSide(color: c.border),
        labelStyle: textTheme.bodySmall,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.chip),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? Colors.white : c.surface,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? c.primary : c.surfaceHigh,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? c.primary : c.border,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: brightness == Brightness.dark
            ? const Color(0xFF333743)
            : const Color(0xFF23252D),
        contentTextStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 13.5,
          color: Colors.white,
          fontWeight: FontWeight.w500,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        modalBackgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.sheet),
          ),
        ),
        showDragHandle: true,
        dragHandleColor: c.border,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: c.textSecondary,
          height: 1.5,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: c.border),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: c.primary,
        linearTrackColor: c.surfaceHigh,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: c.navBackground,
        selectedItemColor: c.primary,
        unselectedItemColor: c.textTertiary,
        type: BottomNavigationBarType.fixed,
      ),
      extensions: [c],
    );
  }
}
