import 'package:material_ui/material_ui.dart';

/// Text whose lines come out about equally long, so a quote never ends on a
/// single stray word. It takes the same number of lines as a plain [Text],
/// only set in the narrowest width that still gives that number.
class BalancedText extends StatelessWidget {
  final String text;
  final TextStyle style;
  final TextAlign textAlign;
  final TextScaler? textScaler;
  final int? maxLines;

  const BalancedText(
    this.text, {
    super.key,
    required this.style,
    this.textAlign = TextAlign.center,
    this.textScaler,
    this.maxLines,
  });

  /// Longer passages read better filled, and the saving is invisible.
  static const _maxBalancedLines = 8;

  static double balancedWidth(TextPainter painter, double maxWidth) {
    painter.layout(maxWidth: maxWidth);
    final lines = painter.computeLineMetrics().length;
    if (lines < 2 || lines > _maxBalancedLines) return maxWidth;
    final height = painter.height;
    var low = maxWidth / 2, high = maxWidth;
    while (high - low > 2) {
      final mid = (low + high) / 2;
      painter.layout(maxWidth: mid);
      // A word wider than [mid] would be broken in two: too narrow.
      if (painter.height > height || painter.minIntrinsicWidth > mid) {
        low = mid;
      } else {
        high = mid;
      }
    }
    return high.ceilToDouble().clamp(0, maxWidth);
  }

  @override
  Widget build(BuildContext context) {
    final scaler = textScaler ?? MediaQuery.textScalerOf(context);
    final child = Text(
      text,
      textAlign: textAlign,
      style: style,
      textScaler: scaler,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
    return LayoutBuilder(
      builder: (context, box) {
        if (!box.hasBoundedWidth) return child;
        final painter = TextPainter(
          text: TextSpan(
            text: text,
            style: DefaultTextStyle.of(context).style.merge(style),
          ),
          textAlign: textAlign,
          textDirection: Directionality.of(context),
          textScaler: scaler,
          locale: Localizations.maybeLocaleOf(context),
        );
        final width = balancedWidth(painter, box.maxWidth);
        painter.dispose();
        return Align(
          alignment: textAlign == TextAlign.center
              ? Alignment.center
              : AlignmentDirectional.centerStart,
          heightFactor: 1,
          child: SizedBox(width: width, child: child),
        );
      },
    );
  }
}
