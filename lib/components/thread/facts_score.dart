import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../riverpods/scene_providers.dart';
import '../../services/app_analytics.dart';
import '../../services/facts_game.dart';
import '../../theme/app_theme.dart';
import 'alpine.dart';
import 'message_actions.dart';
import 'q_controls.dart';
import 'q_sheet.dart';
import 'share_card.dart';

/// One dot per question of the day: [color] for right, a muted fill for
/// wrong, an empty ring for not answered yet.
class FactsScoreDots extends StatelessWidget {
  final List<bool> results;
  final int total;
  final double size;
  final double gap;

  /// Ink by default, which reads on every share backdrop.
  final Color? color;

  const FactsScoreDots({
    super.key,
    required this.results,
    this.total = kFactsPerDay,
    this.size = 12,
    this.gap = 8,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.q;
    final right = results.where((r) => r).length;
    final wrong = results.length - right;
    return Semantics(
      label: '$right right, $wrong wrong',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < total; i++) ...[
            if (i > 0) SizedBox(width: gap),
            Container(
              key: ValueKey('facts-dot-$i'),
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i >= results.length
                    ? Colors.transparent
                    : results[i]
                    ? color ?? t.ink
                    : t.mute.withValues(alpha: 0.32),
                border: i >= results.length
                    ? Border.all(color: t.line, width: 1.5)
                    : null,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The card a fact is played on; the score takes its place at the end.
BoxDecoration factCardDecoration(BuildContext context) => BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      context.q.surf,
      Color.alphaBlend(
        JournalSection.facts.tint(context).withValues(alpha: .12),
        context.q.surf,
      ),
    ],
  ),
  borderRadius: BorderRadius.circular(26),
  border: Border.all(color: context.q.line),
);

/// The end of the day's round, on the same card as the questions: the score
/// large in the serif, a verdict, the dots and the streak, with Share score
/// and Browse facts where False and True were.
class FactsResultCard extends StatelessWidget {
  final FactsRound round;
  final int streak;
  final int best;
  final VoidCallback onShare;
  final VoidCallback onBrowse;

  const FactsResultCard({
    super.key,
    required this.round,
    required this.streak,
    required this.best,
    required this.onShare,
    required this.onBrowse,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.q;
    final qt = context.qt;
    final streakLabel = factsStreakLabel(streak);
    final bestLine = best > streak ? 'Best $best' : null;
    final bar = MediaQuery.paddingOf(context).bottom;
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(22, 6, 22, 16 + bar),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (box.maxHeight - 22 - bar).clamp(0, double.infinity),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const SizedBox(height: 4),
              Container(
                width: double.infinity,
                decoration: factCardDecoration(context),
                padding: const EdgeInsets.fromLTRB(18, 30, 18, 30),
                child: Column(
                  children: [
                    Text(
                      'TODAY’S ROUND',
                      style: qt.overline.copyWith(color: t.acc),
                    ),
                    const SizedBox(height: 18),
                    Semantics(
                      label: '${round.correct} out of $kFactsPerDay today',
                      excludeSemantics: true,
                      child: Text(
                        '${round.correct}/$kFactsPerDay',
                        style: qt.quoteSpotlight.copyWith(
                          fontSize: 76,
                          height: 1,
                          color: t.ink,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      factsVerdict(round.correct),
                      textAlign: TextAlign.center,
                      style: qt.sectionTitle,
                    ),
                    const SizedBox(height: 24),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: FactsScoreDots(
                        results: round.results,
                        size: 14,
                        gap: 9,
                        color: t.acc,
                      ),
                    ),
                    const SizedBox(height: 26),
                    Container(width: 30, height: 2, color: t.acc),
                    const SizedBox(height: 16),
                    Text(
                      [?streakLabel, ?bestLine].join(' · '),
                      textAlign: TextAlign.center,
                      style: qt.rowTitle,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'A new round of $kFactsPerDay arrives tomorrow.',
                      textAlign: TextAlign.center,
                      style: qt.meta,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 18),
                child: Row(
                  children: [
                    Expanded(
                      child: SecondaryButton(
                        label: 'Browse facts',
                        onPressed: onBrowse,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: PrimaryButton(
                        // Short enough to fit half a 360dp phone with the icon.
                        label: 'Share score',
                        icon: kShareIcon,
                        onPressed: onShare,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The score as a share image, in the share card's look: the eyebrow,
/// the score large in the serif, the dots, the streak and the Quotely
/// mark. It never shows the facts or the answers.
class FactsScoreShareCard extends StatelessWidget {
  final List<bool> results;
  final int streak;
  final BackdropStyle backdrop;
  final ImageProvider? poster;
  final DateTime? day;

  const FactsScoreShareCard({
    super.key,
    required this.results,
    required this.streak,
    this.backdrop = BackdropStyle.poster,
    this.poster,
    this.day,
  });

  static const eyebrow = 'Quotely · True or false';

  @override
  Widget build(BuildContext context) {
    final t = context.q;
    final qt = context.qt;
    final correct = results.where((r) => r).length;
    final streakLabel = factsStreakLabel(streak);
    return SizedBox.fromSize(
      size: ShareCard.size,
      child: Material(
        type: MaterialType.transparency,
        child: ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              ShareCardBackground(backdrop: backdrop, poster: poster, day: day),
              Padding(
                padding: const EdgeInsets.fromLTRB(30, 34, 30, 26),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      eyebrow.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: qt.overline.copyWith(color: t.ink, fontSize: 11),
                    ),
                    const Spacer(),
                    Text(
                      '$correct/$kFactsPerDay',
                      maxLines: 1,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontFamily: kFontSerif,
                        fontWeight: FontWeight.w400,
                        fontSize: 120,
                        height: 1,
                        letterSpacing: -2,
                        color: t.ink,
                        leadingDistribution: TextLeadingDistribution.even,
                      ),
                    ),
                    const SizedBox(height: 22),
                    FactsScoreDots(results: results, size: 18, gap: 10),
                    const SizedBox(height: 26),
                    Container(width: 28, height: 2, color: t.ink),
                    const SizedBox(height: 12),
                    Text(
                      streakLabel ?? 'Played today',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: qt.rowTitle.copyWith(fontSize: 16),
                    ),
                    const Spacer(),
                    const ShareCardMark(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The day's scene poster, the same one the page backdrop uses.
Future<String?> _dayPosterUrl(BuildContext context) async {
  try {
    final container = ProviderScope.containerOf(context, listen: false);
    final sotd = await container
        .read(sceneOfTheDayProvider.future)
        .timeout(const Duration(seconds: 2));
    final url = sotd?.sceneQuote.posterUrl;
    return url == null || url.isEmpty ? null : url;
  } catch (_) {
    return null;
  }
}

/// Renders [FactsScoreShareCard] offscreen: PNG bytes at 1080x1350.
Future<Uint8List?> renderFactsScoreCard(
  BuildContext context, {
  required List<bool> results,
  required int streak,
}) async {
  final bg = await loadShareBackground(
    context,
    posterUrl: () => _dayPosterUrl(context),
  );
  if (bg == null || !context.mounted) return null;
  return captureShareImage(
    context,
    FactsScoreShareCard(
      results: results,
      streak: streak,
      backdrop: bg.backdrop,
      poster: bg.poster,
    ),
  );
}

void _logShared(FactsRound round, int streak, String format) =>
    logAppEvent('facts_score_shared', {
      'score': round.correct,
      'total': kFactsPerDay,
      'streak': streak,
      'format': format,
    });

/// Share my score: the same small sheet as any share, image first.
Future<void> shareFactsScore(
  BuildContext context, {
  required FactsRound round,
  required int streak,
}) {
  HapticFeedback.selectionClick();
  final origin = shareOriginOf(context);
  final text = factsScoreShareText(
    correct: round.correct,
    streak: streak,
    platform: defaultTargetPlatform,
  );
  const subject = 'My True or False score on Quotely';
  return showQSheet(
    context,
    builder: (sheet) => QSheetFrame(
      title: 'Share my score',
      child: Column(
        children: [
          ShareImageAction(
            onShare: (onRendered) async {
              final bytes = await renderFactsScoreCard(
                context,
                results: round.results,
                streak: streak,
              );
              if (!onRendered()) return;
              if (bytes == null) {
                _logShared(round, streak, 'text');
                await shareThenMaybeAskForReview(
                  ShareParams(
                    text: text,
                    subject: subject,
                    sharePositionOrigin: origin,
                  ),
                );
                return;
              }
              const name = 'quotely-true-or-false.png';
              _logShared(round, streak, 'image');
              await shareThenMaybeAskForReview(
                ShareParams(
                  files: [
                    XFile.fromData(bytes, mimeType: 'image/png', name: name),
                  ],
                  fileNameOverrides: [name],
                  text: text,
                  subject: subject,
                  sharePositionOrigin: origin,
                ),
              );
            },
          ),
          SheetAction(
            icon: Icons.notes_rounded,
            label: 'Share as text',
            onTap: () {
              Navigator.of(sheet).pop();
              _logShared(round, streak, 'text');
              shareThenMaybeAskForReview(
                ShareParams(
                  text: text,
                  subject: subject,
                  sharePositionOrigin: origin,
                ),
              );
            },
          ),
        ],
      ),
    ),
  );
}
