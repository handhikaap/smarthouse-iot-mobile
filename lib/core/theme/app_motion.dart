import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Token gerak Smart House 1. Ambil dengan `context.motion`.
///
/// Gerak hanya dipakai untuk memberi tahu (status berubah, perintah menunggu,
/// data baru masuk), bukan hiasan. Bila "Hapus animasi" di pengaturan
/// aksesibilitas OS aktif, semua durasi menjadi nol dan gerak berulang berhenti;
/// informasinya tetap tampil utuh.
@immutable
class HouseMotion {
  final bool reduced;

  const HouseMotion._(this.reduced);

  static const full = HouseMotion._(false);
  static const reducedMotion = HouseMotion._(true);

  Duration _ms(int ms) => reduced ? Duration.zero : Duration(milliseconds: ms);

  /// Lampu indikator, label status, dan sakelar berganti keadaan.
  Duration get micro => _ms(160);

  /// Nilai sensor baru masuk.
  Duration get value => _ms(200);

  /// Komponen berganti isi (kerangka -> konten, tombol -> status menunggu).
  Duration get component => _ms(220);

  /// Tinggi/tata letak berubah (banner muncul atau hilang).
  Duration get layout => _ms(280);

  /// Satu siklus gerak berulang (lampu bahaya, kerangka memuat, sirine).
  /// >= 1 detik, jauh di bawah ambang kedip 3 Hz.
  Duration get ambientCycle => const Duration(milliseconds: 1600);

  /// Gerak berulang hanya bila animasi tidak dimatikan pengguna.
  bool get ambient => !reduced;

  static const Curve enter = Curves.easeOutCubic;
  static const Curve exit = Curves.easeInCubic;
  static const Curve standard = Curves.easeInOutCubic;
}

extension HouseMotionX on BuildContext {
  HouseMotion get motion => MediaQuery.disableAnimationsOf(this)
      ? HouseMotion.reducedMotion
      : HouseMotion.full;
}

/// Getaran bermakna. Android sendiri mematuhi sakelar "Getaran sentuh" pengguna.
abstract final class HouseHaptics {
  /// Menekan tombol / sakelar perintah.
  static void tap() => HapticFeedback.selectionClick();

  /// Perangkat mengonfirmasi perintah.
  static void confirmed() => HapticFeedback.lightImpact();

  /// Perintah gagal, ditolak, atau tidak terkonfirmasi.
  static void failed() => HapticFeedback.heavyImpact();
}

/// Transisi halaman bawaan platform (termasuk predictive back di Android),
/// tetapi langsung tanpa gerak bila pengguna mematikan animasi.
class MotionAwarePageTransitionsBuilder extends PageTransitionsBuilder {
  final PageTransitionsBuilder inner;

  const MotionAwarePageTransitionsBuilder(this.inner);

  @override
  Duration get transitionDuration => inner.transitionDuration;

  @override
  Duration get reverseTransitionDuration => inner.reverseTransitionDuration;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      inner.delegatedTransition;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return inner.buildTransitions(
      route,
      context,
      animation,
      secondaryAnimation,
      child,
    );
  }
}
