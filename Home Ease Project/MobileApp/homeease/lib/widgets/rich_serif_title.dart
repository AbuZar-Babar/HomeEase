import 'package:flutter/material.dart';

import '../theme/home_ease_theme.dart';

/// Editorial serif heading where words wrapped in `*asterisks*` are set in
/// italics, e.g. `'Not sure *who* you need *today*?'`.
class RichSerifTitle extends StatelessWidget {
  const RichSerifTitle(
    this.text, {
    super.key,
    this.size = 28,
    this.color = HomeEaseTheme.onDark,
    this.textAlign = TextAlign.start,
    this.maxLines,
  });

  final String text;
  final double size;
  final Color color;
  final TextAlign textAlign;
  final int? maxLines;

  /// The text without emphasis markers (useful for semantics and tests).
  String get plainText => text.replaceAll('*', '');

  @override
  Widget build(BuildContext context) {
    final base = HomeEaseTheme.serif(size: size, color: color, height: 1.12);
    final italic = base.copyWith(fontStyle: FontStyle.italic);
    final parts = text.split('*');
    return Semantics(
      label: plainText,
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(
          children: [
            for (var i = 0; i < parts.length; i++)
              if (parts[i].isNotEmpty)
                TextSpan(text: parts[i], style: i.isOdd ? italic : base),
          ],
        ),
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
      ),
    );
  }
}
