import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Gerak berulang yang pelan (napas). [builder] menerima nilai 0..1.
///
/// Mati bila [active] false atau pengguna mematikan animasi (nilai tetap 0.5),
/// dan otomatis berhenti saat halaman tidak terlihat (TickerMode).
class AmbientPulse extends StatefulWidget {
  final bool active;
  final Widget? child;
  final Widget Function(BuildContext context, double t, Widget? child) builder;

  const AmbientPulse({
    super.key,
    this.active = true,
    this.child,
    required this.builder,
  });

  @override
  State<AmbientPulse> createState() => _AmbientPulseState();
}

class _AmbientPulseState extends State<AmbientPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(AmbientPulse oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final motion = context.motion;
    final run = widget.active && motion.ambient;
    if (run && !_controller.isAnimating) {
      _controller.duration = motion.ambientCycle;
      _controller.repeat();
    } else if (!run && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_controller.isAnimating) {
      return widget.builder(context, 0.5, widget.child);
    }
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      // Gelombang sinus: naik-turun mulus tanpa sentakan di ujung siklus.
      builder: (context, child) => widget.builder(
        context,
        0.5 - 0.5 * math.cos(_controller.value * 2 * math.pi),
        child,
      ),
    );
  }
}

/// Nilai yang berganti (angka sensor, label status): yang lama turun memudar,
/// yang baru naik. Tidak ada angka antara yang dikarang, teks selalu nilai asli.
class ValueChange extends StatelessWidget {
  final Object value;
  final Widget child;
  final AlignmentGeometry alignment;

  const ValueChange({
    super.key,
    required this.value,
    required this.child,
    this.alignment = AlignmentDirectional.centerStart,
  });

  @override
  Widget build(BuildContext context) {
    final motion = context.motion;
    return AnimatedSwitcher(
      duration: motion.value,
      switchInCurve: HouseMotion.enter,
      switchOutCurve: HouseMotion.exit,
      layoutBuilder: (current, previous) =>
          Stack(alignment: alignment, children: [...previous, ?current]),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.3),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: KeyedSubtree(key: ValueKey(value), child: child),
    );
  }
}

/// Perpindahan antarkeadaan (memuat, galat, isi; tombol, menunggu) dengan
/// memudar. [child] wajib punya key yang berbeda per keadaan.
class StateSwitcher extends StatelessWidget {
  final Widget child;

  const StateSwitcher({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: context.motion.component,
      switchInCurve: HouseMotion.enter,
      switchOutCurve: HouseMotion.exit,
      // Isi yang sedang memudar keluar tidak boleh menerima ketukan: tombol
      // perintah yang sudah ditekan tidak bisa ditekan dua kali selama transisi.
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        // Bungkus yang sama + key yang sama: elemen tidak dibuat ulang saat
        // berpindah dari "baru" ke "lama" (posisi gulir tetap).
        children: [
          for (final p in previous) IgnorePointer(key: p.key, child: p),
          if (current != null)
            IgnorePointer(key: current.key, ignoring: false, child: current),
        ],
      ),
      child: child,
    );
  }
}

/// Muncul/hilang dengan tinggi yang mengalir, agar isi di bawahnya tidak
/// melompat (banner peringatan, pesan galat).
class RevealIf extends StatelessWidget {
  final bool visible;
  final Widget child;

  const RevealIf({super.key, required this.visible, required this.child});

  @override
  Widget build(BuildContext context) {
    final motion = context.motion;
    return AnimatedSize(
      duration: motion.layout,
      curve: HouseMotion.standard,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: motion.component,
        child: visible
            ? KeyedSubtree(key: const ValueKey('shown'), child: child)
            : const SizedBox(key: ValueKey('hidden'), width: double.infinity),
      ),
    );
  }
}

/// Kerangka halaman saat data pertama kali dimuat: blok-blok seukuran kartu
/// yang bernapas pelan, sehingga tata letak tidak melompat saat isi tiba.
class LoadingSkeleton extends StatelessWidget {
  final List<double> blockHeights;
  final EdgeInsetsGeometry padding;

  const LoadingSkeleton({
    super.key,
    required this.blockHeights,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 32),
  });

  @override
  Widget build(BuildContext context) {
    final c = context.house;
    return Semantics(
      label: 'Memuat data',
      child: ExcludeSemantics(
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          padding: padding,
          child: AmbientPulse(
            builder: (context, t, child) =>
                Opacity(opacity: 0.55 + 0.45 * t, child: child),
            child: Column(
              children: [
                for (var i = 0; i < blockHeights.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  Container(
                    height: blockHeights[i],
                    decoration: BoxDecoration(
                      color: c.raised,
                      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Data di layar adalah salinan terakhir karena pembaruan gagal.
/// Tidak boleh terlihat seperti data langsung.
class StaleDataBanner extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const StaleDataBanner({
    super.key,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.house;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        decoration: BoxDecoration(
          color: c.caution.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(AppTheme.cardRadius),
          border: Border.all(color: c.caution.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            Icon(Icons.cloud_off_outlined, size: 20, color: c.caution),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tidak tersambung',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    message,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: c.textSecondary,
                      fontFeatures: tabularFigures,
                    ),
                  ),
                ],
              ),
            ),
            TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
          ],
        ),
      ),
    );
  }
}
