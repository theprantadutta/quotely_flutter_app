import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';
import 'q_controls.dart';
import 'q_image.dart';

/// Header for an author or a title, built on extreme scale: the name very
/// large, everything around it tiny, nothing in between. It sits in three
/// planes: the portrait or poster at the back, fading into the page, the
/// name over its faded lower part, and the actions in front.
class BigNameHeader extends StatelessWidget {
  final String name;
  final String? imageUrl;

  /// Width / height of the picture: 4:5 for a portrait, 2:3 for a poster.
  final double imageAspect;

  /// Tiny mono line above the name ("ANIME"). Never the accent: it isn't tappable.
  final String? overline;

  /// Tiny mono lines under the name ("NOVELIST · 1903–1950").
  final String? caption;

  /// Follow and friends, on one row under the caption.
  final List<Widget> actions;

  /// Bio or description, under the actions.
  final String? about;

  final Object? heroTag;

  const BigNameHeader({
    super.key,
    required this.name,
    this.imageUrl,
    this.imageAspect = 4 / 5,
    this.overline,
    this.caption,
    this.actions = const [],
    this.about,
    this.heroTag,
  });

  static const _maxSize = 84.0;
  static const _minSize = 34.0;
  static const _maxLines = 4;

  /// The largest size at which every word fits on a line and the name takes
  /// at most [_maxLines] lines. Never scaled by the system text size: it is
  /// already far larger than any setting would make it.
  static double fitSize(String name, TextStyle base, double width) {
    final words = name.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    for (var s = _maxSize; s > _minSize; s -= 2) {
      final style = base.copyWith(fontSize: s);
      final wordsFit = words.every((w) {
        final p = TextPainter(
          text: TextSpan(text: w, style: style),
          maxLines: 1,
          textDirection: TextDirection.ltr,
          textScaler: TextScaler.noScaling,
        )..layout();
        final ok = p.width <= width;
        p.dispose();
        return ok;
      });
      if (!wordsFit) continue;
      final all = TextPainter(
        text: TextSpan(text: name, style: style),
        maxLines: _maxLines,
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.noScaling,
      )..layout(maxWidth: width);
      final ok = !all.didExceedMaxLines;
      all.dispose();
      if (ok) return s;
    }
    return _minSize;
  }

  @override
  Widget build(BuildContext context) {
    final qt = context.qt;
    final hasImage = imageUrl != null && imageUrl!.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final imageW = (w * 0.46).clamp(132.0, 220.0);
          final imageH = imageW / imageAspect;
          final base = qt.titlePush.copyWith(
            height: 0.92,
            letterSpacing: -0.02 * _maxSize,
          );
          final size = fitSize(name, base.copyWith(letterSpacing: 0), w);
          final nameStyle = base.copyWith(
            fontSize: size,
            letterSpacing: -0.02 * size,
          );

          final words = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  name,
                  style: nameStyle,
                  textScaler: TextScaler.noScaling,
                ),
              ),
              if (caption != null && caption!.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  caption!.toUpperCase(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: qt.overline,
                ),
              ],
            ],
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  // Keeps the faded bottom of the picture inside the header
                  // when the name is short.
                  if (hasImage) SizedBox(height: imageH * 0.92, width: w),
                  if (hasImage)
                    Positioned(
                      top: 0,
                      right: 0,
                      child: _FadedPicture(
                        url: imageUrl!,
                        width: imageW,
                        height: imageH,
                        heroTag: heroTag,
                        name: name,
                      ),
                    ),
                  Padding(
                    // The name starts over the faded lower part of the picture.
                    padding: EdgeInsets.only(top: hasImage ? imageH * 0.6 : 8),
                    child: words,
                  ),
                  if (overline != null && overline!.isNotEmpty)
                    Positioned(
                      top: 4,
                      left: 0,
                      right: hasImage ? imageW + 12 : 0,
                      child: Text(
                        overline!.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: qt.overline,
                      ),
                    ),
                ],
              ),
              if (actions.isNotEmpty) ...[
                const SizedBox(height: 18),
                Wrap(
                  spacing: 14,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: actions,
                ),
              ],
              if (about != null && about!.isNotEmpty) ...[
                const SizedBox(height: 16),
                MoreText(text: about!),
              ],
              const SizedBox(height: 8),
            ],
          );
        },
      ),
    );
  }
}

/// The picture behind the name, fading out downwards into the page.
class _FadedPicture extends StatelessWidget {
  final String url;
  final double width;
  final double height;
  final Object? heroTag;
  final String name;

  const _FadedPicture({
    required this.url,
    required this.width,
    required this.height,
    required this.heroTag,
    required this.name,
  });

  @override
  Widget build(BuildContext context) {
    Widget picture = ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
        stops: [0, 0.35, 1],
      ).createShader(rect),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        child: QNetworkImage(
          url: url,
          width: width,
          height: height,
          initials: initialsOf(name),
          initialsSize: 26,
        ),
      ),
    );
    if (heroTag != null) picture = Hero(tag: heroTag!, child: picture);
    return Semantics(label: name, image: true, child: picture);
  }
}

/// A filled ink pill: the one main action on a header (Follow).
class InkPill extends StatelessWidget {
  final String label;
  final bool filled;
  final VoidCallback onTap;
  final String? semanticLabel;
  final bool? toggled;

  const InkPill({
    super.key,
    required this.label,
    required this.onTap,
    this.filled = true,
    this.semanticLabel,
    this.toggled,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.q;
    return Semantics(
      button: true,
      toggled: toggled,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            color: filled ? t.ink : null,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: t.ink),
          ),
          child: Text(
            label,
            style: context.qt.chip.copyWith(
              fontWeight: FontWeight.w600,
              color: filled ? t.bg : t.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// A tiny mono fact next to the actions ("20 QUOTES"). Not tappable, so no
/// border and no accent.
class HeaderFact extends StatelessWidget {
  final String text;
  const HeaderFact(this.text, {super.key});

  @override
  Widget build(BuildContext context) =>
      Text(text.toUpperCase(), style: context.qt.overline);
}

/// A text link in the accent, the one colour that means "tap this".
class HeaderLink extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final IconData? icon;

  const HeaderLink({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.q;
    return HitTarget(
      onTap: onTap,
      semanticLabel: label,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Wraps instead of overflowing at large text sizes.
            Flexible(
              child: Text(
                label,
                style: context.qt.chip.copyWith(
                  fontWeight: FontWeight.w600,
                  color: t.accInk,
                ),
              ),
            ),
            if (icon != null) ...[
              const SizedBox(width: 3),
              Icon(icon, size: 15, color: t.accInk),
            ],
          ],
        ),
      ),
    );
  }
}

/// Small body text: [lines] lines, then "More" if there is more.
class MoreText extends StatefulWidget {
  final String text;
  final int lines;
  const MoreText({super.key, required this.text, this.lines = 3});

  @override
  State<MoreText> createState() => _MoreTextState();
}

class _MoreTextState extends State<MoreText> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final style = context.qt.body.copyWith(height: 1.5);
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          maxLines: widget.lines,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: constraints.maxWidth);
        final long = painter.didExceedMaxLines;
        painter.dispose();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              alignment: Alignment.topLeft,
              child: Text(
                widget.text,
                maxLines: _open ? null : widget.lines,
                overflow: _open ? null : TextOverflow.ellipsis,
                style: style,
              ),
            ),
            if (long)
              HitTarget(
                onTap: () => setState(() => _open = !_open),
                semanticLabel: _open ? 'Show less' : 'Show more',
                // Right padding keeps the label wider than the 48px tap
                // target, so it isn't centred away from the text's edge.
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 6, 16, 6),
                  child: Text(
                    _open ? 'Less' : 'More',
                    style: context.qt.chip.copyWith(
                      fontWeight: FontWeight.w600,
                      color: context.q.accInk,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
