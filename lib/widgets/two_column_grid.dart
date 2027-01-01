import 'package:flutter/material.dart';

/// Grid 2 kolom dengan tinggi baris mengikuti isi. Pada teks yang diperbesar
/// (aksesibilitas) menjadi 1 kolom agar nilai dan nama tidak terpotong.
class TwoColumnGrid extends StatelessWidget {
  final List<Widget> children;

  const TwoColumnGrid({super.key, required this.children});

  static const double _gap = 12;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final needed = MediaQuery.textScalerOf(context).scale(14) * 9.5;
        final columns = (constraints.maxWidth - _gap) / 2 >= needed ? 2 : 1;
        return Column(
          children: [
            for (var r = 0; r < children.length; r += columns) ...[
              if (r > 0) const SizedBox(height: _gap),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = r; i < r + columns; i++) ...[
                      if (i > r) const SizedBox(width: _gap),
                      Expanded(
                        child: i < children.length
                            ? children[i]
                            : const SizedBox(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
