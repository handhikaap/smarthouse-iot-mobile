import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_house_app/core/theme/app_theme.dart';

// Regresi: label ChoiceChip sempat berwarna null (tampil putih di Android)
// karena chipTheme memakai WidgetStateTextStyle.
void main() {
  for (final (name, theme) in [
    ('light', AppTheme.light),
    ('dark', AppTheme.dark),
  ]) {
    testWidgets('label ChoiceChip punya warna tema ($name)', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Row(
              children: [
                ChoiceChip(
                  label: const Text('dipilih'),
                  selected: true,
                  onSelected: (_) {},
                ),
                ChoiceChip(
                  label: const Text('biasa'),
                  selected: false,
                  onSelected: (_) {},
                ),
              ],
            ),
          ),
        ),
      );
      final c = theme.extension<HouseColors>()!;
      Color? colorOf(String text) => tester
          .widget<RichText>(
            find.descendant(
              of: find.text(text),
              matching: find.byType(RichText),
            ),
          )
          .text
          .style
          ?.color;

      expect(colorOf('dipilih'), c.onAccent);
      expect(colorOf('biasa'), c.textSecondary);
    });
  }
}
