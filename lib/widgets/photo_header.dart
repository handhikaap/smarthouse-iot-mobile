import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_theme.dart';

/// Foto header yang melebur ke warna kanvas di atas dan bawah, supaya teks
/// di atasnya terbaca di tema terang maupun gelap. Tinggi mengikuti [child].
class PhotoHeader extends StatelessWidget {
  final String image;
  final Widget child;

  /// Tinggi area foto tanpa teks di dasar [child]. Selubung tetap pekat sampai
  /// batas ini, jadi teks terbaca di layar pendek dan pada teks besar.
  final double? photoSpace;

  const PhotoHeader({
    super.key,
    required this.image,
    required this.child,
    this.photoSpace,
  });

  static const _maxPhotoWidth = 720.0;

  /// Jendela lebar (web/tablet): foto selebar layar akan pecah dan terpotong
  /// jadi pita, jadi lebarnya dibatasi dan sisinya memudar ke kanvas.
  Widget _widePhoto(Color canvas) {
    final clear = canvas.withValues(alpha: 0);
    return Center(
      child: Container(
        width: _maxPhotoWidth,
        height: double.infinity,
        foregroundDecoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [canvas, clear, clear, canvas],
            stops: const [0, 0.25, 0.75, 1],
          ),
        ),
        child: Image.asset(image, fit: BoxFit.cover),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canvas = context.house.canvas;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Stack(
        children: [
          // 1 px lebih pendek dari selubungnya: pada tinggi pecahan, tepi foto
          // tidak mengintip sebagai garis tipis.
          Positioned.fill(
            bottom: 1,
            child: ExcludeSemantics(
              child: LayoutBuilder(
                builder: (_, box) => box.maxWidth <= _maxPhotoWidth
                    ? Image.asset(
                        image,
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                      )
                    : _widePhoto(canvas),
              ),
            ),
          ),
          Positioned.fill(
            child: LayoutBuilder(
              builder: (_, box) {
                final space = photoSpace;
                final textEnd = space == null
                    ? 0.42
                    : (1 - space / box.maxHeight).clamp(0.42, 0.9);
                return DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        canvas.withValues(alpha: 0.9),
                        canvas.withValues(alpha: 0.85),
                        canvas.withValues(alpha: 0.05),
                        canvas,
                      ],
                      stops: [0, textEnd, (1 + textEnd) / 2, 1],
                    ),
                  ),
                );
              },
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Tombol ikon bulat di atas foto (kembali, muat ulang, notifikasi).
ButtonStyle roundIconStyle(BuildContext context) {
  final c = context.house;
  return IconButton.styleFrom(
    backgroundColor: c.surface,
    foregroundColor: c.textPrimary,
    minimumSize: const Size.square(44),
  );
}
