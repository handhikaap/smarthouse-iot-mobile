import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Banner peringatan di Dashboard saat ada subsistem dalam kondisi bahaya.
class AlertBanner extends StatelessWidget {
  final List<String> titles;

  const AlertBanner({super.key, required this.titles});

  @override
  Widget build(BuildContext context) {
    final c = context.house;
    // Bahaya baru dibacakan TalkBack/VoiceOver tanpa harus difokuskan.
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: c.negative.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(AppTheme.cardRadius),
          border: Border.all(color: c.negative.withValues(alpha: 0.24)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.warning_amber_rounded, size: 20, color: c.negative),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Peringatan: ${titles.join(', ')}',
                    style: TextStyle(
                      color: c.negative,
                      fontWeight: FontWeight.w500,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Buka subsistem terkait untuk melihat detail sensor',
                    style: TextStyle(color: c.textSecondary, fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
