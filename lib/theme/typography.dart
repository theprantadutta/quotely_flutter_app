import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Editorial reading face paired with a geometric interface.
const kFontUi = 'Manrope';
const kFontSerif = 'Newsreader';
const kFontMono = 'IBMPlexMono';

/// Appearance → Reading font. Changes quote/fact text only. Serif is the
/// default in this design.
enum ReadingFont { sans, serif, mono }

extension ReadingFontLabel on ReadingFont {
  String get label => switch (this) {
    ReadingFont.sans => 'Sans',
    ReadingFont.serif => 'Serif',
    ReadingFont.mono => 'Mono',
  };

  String get family => switch (this) {
    ReadingFont.sans => kFontUi,
    ReadingFont.serif => kFontSerif,
    ReadingFont.mono => kFontMono,
  };

  FontWeight get weight => FontWeight.w500;

  double get sizeFactor => switch (this) {
    ReadingFont.serif => 1.0,
    ReadingFont.sans => 0.87,
    ReadingFont.mono => 0.74,
  };
}

/// Flutter letter-spacing is absolute, the design specifies em.
double _em(double size, double em) => size * em;

TextStyle _ui(
  double size,
  FontWeight weight,
  Color color, {
  double em = 0,
  double height = 1.35,
  String family = kFontUi,
}) => TextStyle(
  fontFamily: family,
  fontSize: size,
  fontWeight: weight,
  letterSpacing: _em(size, em),
  height: height,
  color: color,
  leadingDistribution: TextLeadingDistribution.even,
);

/// Every text style in the design, with its default color applied. Screens
/// `copyWith` only when a different color is called for.
///
/// Headings are the display serif at a single weight: hierarchy comes from
/// size and space, not boldness. The quote styles carry the reading font and
/// the Appearance text-size multiplier, so changing either restyles live.
@immutable
class QuotelyText extends ThemeExtension<QuotelyText> {
  final ReadingFont readingFont;
  final double quoteScale;

  final TextStyle displayOnboarding;
  final TextStyle titleScreen;
  final TextStyle titlePush;
  final TextStyle titleDetail;
  final TextStyle sectionTitle;
  final TextStyle rowTitle;
  final TextStyle body;
  final TextStyle meta;
  final TextStyle label;
  final TextStyle chip;
  final TextStyle overline;
  final TextStyle caption;
  final TextStyle badge;
  final TextStyle button;
  final TextStyle buttonSecondary;

  /// Full-screen feed: the one line on screen.
  final TextStyle quoteSpotlight;
  final TextStyle quoteHero;
  final TextStyle quoteFeature;
  final TextStyle quoteFact;
  final TextStyle quoteBody;
  final TextStyle quoteCompact;

  const QuotelyText._({
    required this.readingFont,
    required this.quoteScale,
    required this.displayOnboarding,
    required this.titleScreen,
    required this.titlePush,
    required this.titleDetail,
    required this.sectionTitle,
    required this.rowTitle,
    required this.body,
    required this.meta,
    required this.label,
    required this.chip,
    required this.overline,
    required this.caption,
    required this.badge,
    required this.button,
    required this.buttonSecondary,
    required this.quoteSpotlight,
    required this.quoteHero,
    required this.quoteFeature,
    required this.quoteFact,
    required this.quoteBody,
    required this.quoteCompact,
  });

  factory QuotelyText.build(
    QuotelyTokens t, {
    ReadingFont readingFont = ReadingFont.serif,
    double quoteScale = 1.0,
  }) {
    TextStyle quote(double size, double h, {double em = -0.01}) {
      final s = size * quoteScale * readingFont.sizeFactor;
      return TextStyle(
        fontFamily: readingFont.family,
        fontSize: s,
        fontWeight: readingFont.weight,
        letterSpacing: readingFont == ReadingFont.mono ? 0 : _em(s, em),
        height: h,
        color: t.ink,
        leadingDistribution: TextLeadingDistribution.even,
      );
    }

    TextStyle display(double size, {double h = 1.05, double em = -0.01}) => _ui(
      size,
      FontWeight.w500,
      t.ink,
      em: em,
      height: h,
      family: kFontSerif,
    );

    return QuotelyText._(
      readingFont: readingFont,
      quoteScale: quoteScale,
      displayOnboarding: display(34, h: 1.12, em: -0.015),
      titleScreen: _ui(31, FontWeight.w800, t.ink, em: -.048, height: 1.15),
      titlePush: _ui(25, FontWeight.w800, t.ink, em: -.035, height: 1.15),
      titleDetail: display(31, h: 1.1),
      sectionTitle: display(24, h: 1.15),
      rowTitle: _ui(15, FontWeight.w700, t.ink),
      body: _ui(14, FontWeight.w500, t.mute, height: 1.5),
      meta: _ui(13, FontWeight.w500, t.mute),
      label: _ui(12.5, FontWeight.w500, t.mute),
      chip: _ui(13.5, FontWeight.w500, t.ink),
      overline: _ui(
        10.5,
        FontWeight.w500,
        t.mute,
        em: 0.095,
        height: 1.2,
        family: kFontMono,
      ),
      caption: _ui(11.5, FontWeight.w500, t.mute),
      badge: _ui(
        9.5,
        FontWeight.w600,
        t.ink,
        em: 0.08,
        height: 1,
        family: kFontMono,
      ),
      button: _ui(15, FontWeight.w800, t.onAcc, height: 1),
      buttonSecondary: _ui(15, FontWeight.w600, t.ink, height: 1),
      quoteSpotlight: quote(35, 1.14, em: -0.015),
      quoteHero: quote(27, 1.17),
      quoteFeature: quote(25, 1.15),
      quoteFact: quote(27, 1.17),
      quoteBody: quote(21, 1.25),
      quoteCompact: quote(21, 1.2),
    );
  }

  @override
  QuotelyText copyWith() => this;

  @override
  QuotelyText lerp(ThemeExtension<QuotelyText>? other, double t) {
    if (other is! QuotelyText) return this;
    TextStyle l(TextStyle a, TextStyle b) => TextStyle.lerp(a, b, t)!;
    return QuotelyText._(
      readingFont: t < 0.5 ? readingFont : other.readingFont,
      quoteScale: t < 0.5 ? quoteScale : other.quoteScale,
      displayOnboarding: l(displayOnboarding, other.displayOnboarding),
      titleScreen: l(titleScreen, other.titleScreen),
      titlePush: l(titlePush, other.titlePush),
      titleDetail: l(titleDetail, other.titleDetail),
      sectionTitle: l(sectionTitle, other.sectionTitle),
      rowTitle: l(rowTitle, other.rowTitle),
      body: l(body, other.body),
      meta: l(meta, other.meta),
      label: l(label, other.label),
      chip: l(chip, other.chip),
      overline: l(overline, other.overline),
      caption: l(caption, other.caption),
      badge: l(badge, other.badge),
      button: l(button, other.button),
      buttonSecondary: l(buttonSecondary, other.buttonSecondary),
      quoteSpotlight: l(quoteSpotlight, other.quoteSpotlight),
      quoteHero: l(quoteHero, other.quoteHero),
      quoteFeature: l(quoteFeature, other.quoteFeature),
      quoteFact: l(quoteFact, other.quoteFact),
      quoteBody: l(quoteBody, other.quoteBody),
      quoteCompact: l(quoteCompact, other.quoteCompact),
    );
  }
}
