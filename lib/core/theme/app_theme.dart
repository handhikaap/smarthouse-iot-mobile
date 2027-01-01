import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import 'app_motion.dart';

export 'app_motion.dart';

/// Sistem desain Smart House 1.
///
/// Arah: rumah hijau yang terang. Kartu putih membulat di atas kanvas putih
/// kehijauan, foto ruangan sebagai header, dan hijau daun hanya untuk aksi
/// utama, pilihan aktif, dan status "menyala". Semua warna diambil lewat
/// [HouseColors] agar light & dark mode selalu konsisten.
class AppTheme {
  AppTheme._();

  /// Sudut kartu di seluruh aplikasi.
  static const double cardRadius = 20;

  // Aksen merek (hijau daun)
  static const Color _accentLight = Color(0xFF2C7A36);
  static const Color _accentDark = Color(0xFF7CC884);

  static const HouseColors _lightColors = HouseColors(
    canvas: Color(0xFFF4F6F1),
    surface: Color(0xFFFFFFFF),
    raised: Color(0xFFE9EEE5),
    hairline: Color(0x121A211B),
    textPrimary: Color(0xFF1A211B),
    textSecondary: Color(0xFF4C574D),
    textMuted: Color(0xFF5D685E),
    accent: _accentLight,
    onAccent: Color(0xFFFFFFFF),
    positive: Color(0xFF2C7A36),
    // Teks merah tetap >= 4.5:1 di atas tint banner bahaya.
    negative: Color(0xFFB3261E),
    onNegative: Color(0xFFFFFFFF),
    caution: Color(0xFFA84B0B),
    info: Color(0xFF1F6FB2),
  );

  static const HouseColors _darkColors = HouseColors(
    canvas: Color(0xFF101511),
    surface: Color(0xFF1A211B),
    raised: Color(0xFF253026),
    hairline: Color(0x17ECF1EA),
    textPrimary: Color(0xFFECF1EA),
    textSecondary: Color(0xFFB1BCB0),
    textMuted: Color(0xFF939F93),
    accent: _accentDark,
    onAccent: Color(0xFF0F1A11),
    positive: Color(0xFF7CC884),
    negative: Color(0xFFF2706B),
    onNegative: Color(0xFF101511),
    caution: Color(0xFFE5AB4C),
    info: Color(0xFF7DB7EA),
  );

  static ThemeData get light => _build(Brightness.light, _lightColors);
  static ThemeData get dark => _build(Brightness.dark, _darkColors);

  static ThemeData _build(Brightness brightness, HouseColors c) {
    final isDark = brightness == Brightness.dark;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: _accentLight,
          brightness: brightness,
        ).copyWith(
          primary: c.accent,
          onPrimary: c.onAccent,
          surface: c.surface,
          onSurface: c.textPrimary,
          onSurfaceVariant: c.textSecondary,
          surfaceContainerLow: c.surface,
          surfaceContainerHigh: c.raised,
          outline: c.hairline,
          outlineVariant: c.hairline,
          error: c.negative,
        );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: 'Figtree',
    );

    final text = base.textTheme
        .apply(bodyColor: c.textPrimary, displayColor: c.textPrimary)
        .copyWith(
          titleLarge: base.textTheme.titleLarge?.copyWith(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: c.textPrimary,
          ),
          titleMedium: base.textTheme.titleMedium?.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: c.textPrimary,
          ),
          titleSmall: base.textTheme.titleSmall?.copyWith(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: c.textSecondary,
          ),
          bodyLarge: base.textTheme.bodyLarge?.copyWith(fontSize: 15),
          bodyMedium: base.textTheme.bodyMedium?.copyWith(
            fontSize: 14,
            height: 1.4,
          ),
          bodySmall: base.textTheme.bodySmall?.copyWith(
            fontSize: 12,
            color: c.textMuted,
          ),
          labelLarge: base.textTheme.labelLarge?.copyWith(
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        );

    const controlShape = StadiumBorder();

    return base.copyWith(
      scaffoldBackgroundColor: c.canvas,
      textTheme: text,
      extensions: [c],
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          TargetPlatform.android: const MotionAwarePageTransitionsBuilder(
            PredictiveBackPageTransitionsBuilder(),
          ),
          TargetPlatform.iOS: const MotionAwarePageTransitionsBuilder(
            CupertinoPageTransitionsBuilder(),
          ),
          TargetPlatform.windows: MotionAwarePageTransitionsBuilder(
            ZoomPageTransitionsBuilder(),
          ),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: c.canvas,
        foregroundColor: c.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleSpacing: 16,
        titleTextStyle: TextStyle(
          fontFamily: 'Figtree',
          color: c.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
        iconTheme: IconThemeData(color: c.textSecondary, size: 20),
        actionsIconTheme: IconThemeData(color: c.textSecondary, size: 20),
      ),
      iconTheme: IconThemeData(color: c.textMuted, size: 20),
      cardTheme: CardThemeData(
        color: c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        shadowColor: const Color(0xFF14301A).withValues(alpha: 0.18),
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: BorderSide(color: c.hairline),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: c.textMuted,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        horizontalTitleGap: 12,
        minVerticalPadding: 12,
        titleTextStyle: TextStyle(
          fontFamily: 'Figtree',
          color: c.textPrimary,
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
        subtitleTextStyle: TextStyle(
          fontFamily: 'Figtree',
          color: c.textSecondary,
          fontSize: 13,
          height: 1.4,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.raised,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        labelStyle: TextStyle(color: c.textSecondary),
        prefixIconColor: c.textMuted,
        suffixIconColor: c.textMuted,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        // Batas kolom isian perlu kontras >= 3:1 (WCAG 1.4.11), hairline terlalu tipis.
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: c.textMuted.withValues(alpha: 0.7)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: c.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: c.negative),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: c.negative, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.accent,
          foregroundColor: c.onAccent,
          disabledBackgroundColor: c.raised,
          disabledForegroundColor: c.textMuted,
          elevation: 0,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: controlShape,
          textStyle: const TextStyle(
            fontFamily: 'Figtree',
            fontWeight: FontWeight.w600,
            fontSize: 15,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.textPrimary,
          disabledForegroundColor: c.textMuted,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: controlShape,
          side: BorderSide(color: c.hairline),
          textStyle: const TextStyle(
            fontFamily: 'Figtree',
            fontWeight: FontWeight.w600,
            fontSize: 15,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.accent,
          shape: controlShape,
          textStyle: const TextStyle(
            fontFamily: 'Figtree',
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.surface,
        selectedColor: c.accent,
        disabledColor: c.raised,
        side: BorderSide(color: c.hairline),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        shape: const StadiumBorder(),
        // Chip hanya me-resolve warna label per state, bukan TextStyle-nya:
        // WidgetStateTextStyle membuat warna jadi null (tampil putih di Android).
        labelStyle: TextStyle(
          fontFamily: 'Figtree',
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: WidgetStateColor.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? c.onAccent
                : c.textSecondary,
          ),
        ),
      ),
      // Posisi OFF memakai `outline` (= hairline, 1.2:1) untuk kenop & tepi
      // jalur: hampir tak terlihat. textMuted memberi >= 3:1 (WCAG 1.4.11).
      // null = kembali ke bawaan M3 (ON dan nonaktif).
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ||
                  states.contains(WidgetState.disabled)
              ? null
              : c.textMuted,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.transparent
              : states.contains(WidgetState.disabled)
              ? null
              : c.textMuted,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        // Wadah pil mengambang digambar HomeShell.
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 64,
        indicatorColor: c.accent,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysHide,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 22,
            color: states.contains(WidgetState.selected)
                ? c.onAccent
                : c.textMuted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? c.textPrimary
                : c.textMuted,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: TextStyle(
          fontFamily: 'Figtree',
          color: c.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
        contentTextStyle: TextStyle(
          fontFamily: 'Figtree',
          color: c.textSecondary,
          fontSize: 14,
          height: 1.4,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.textPrimary,
        contentTextStyle: TextStyle(
          fontFamily: 'Figtree',
          color: c.canvas,
          fontSize: 14,
        ),
        // Snackbar berwarna kebalikan tema, jadi aksinya ("Batalkan") memakai
        // aksen tema kebalikan: >= 4.5:1 di atas latarnya.
        actionTextColor: isDark ? _accentLight : _accentDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.canvas,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: c.textMuted,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: c.accent),
      dividerTheme: DividerThemeData(color: c.hairline, thickness: 1, space: 1),
      badgeTheme: BadgeThemeData(
        backgroundColor: c.negative,
        textColor: c.onNegative,
        textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
      ),
    );
  }
}

/// Warna peran (role) Smart House. Ambil dengan `context.house`.
@immutable
class HouseColors extends ThemeExtension<HouseColors> {
  final Color canvas;
  final Color surface;
  final Color raised;
  final Color hairline;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color onAccent;
  final Color positive;
  final Color negative;
  final Color onNegative;
  final Color caution;

  /// Biru air: kelembapan dan cuaca.
  final Color info;

  const HouseColors({
    required this.canvas,
    required this.surface,
    required this.raised,
    required this.hairline,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.onAccent,
    required this.positive,
    required this.negative,
    required this.onNegative,
    required this.caution,
    required this.info,
  });

  @override
  HouseColors copyWith() => this;

  @override
  HouseColors lerp(ThemeExtension<HouseColors>? other, double t) {
    if (other is! HouseColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return HouseColors(
      canvas: l(canvas, other.canvas),
      surface: l(surface, other.surface),
      raised: l(raised, other.raised),
      hairline: l(hairline, other.hairline),
      textPrimary: l(textPrimary, other.textPrimary),
      textSecondary: l(textSecondary, other.textSecondary),
      textMuted: l(textMuted, other.textMuted),
      accent: l(accent, other.accent),
      onAccent: l(onAccent, other.onAccent),
      positive: l(positive, other.positive),
      negative: l(negative, other.negative),
      onNegative: l(onNegative, other.onNegative),
      caution: l(caution, other.caution),
      info: l(info, other.info),
    );
  }
}

extension HouseColorsX on BuildContext {
  HouseColors get house => Theme.of(this).extension<HouseColors>()!;
}

/// Angka selalu tabular agar kolom nilai tidak bergeser.
const List<FontFeature> tabularFigures = [FontFeature.tabularFigures()];
