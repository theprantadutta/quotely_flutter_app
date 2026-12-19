import 'package:flutter/scheduler.dart';
import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../riverpods/backdrop_poster_provider.dart';
import '../../riverpods/scene_providers.dart';
import '../../services/activity_service.dart';
import '../../state_providers/scene_state.dart';
import '../../theme/app_theme.dart';
import 'alpine.dart';
import 'balanced_text.dart';
import 'message_actions.dart';
import 'message_bubble.dart';
import 'q_controls.dart';
import 'q_image.dart' show kImageHeaders, QPoster;
import 'q_layout.dart' show ThreadColumn, fadeSwap;
import 'thread_message.dart';

/// Picks a spotlight size so a line of any length fits one screen: short
/// lines go big, long ones step down. Keeps the reading font and scale.
TextStyle spotlightStyle(BuildContext context, String text) {
  final base = context.qt.quoteSpotlight;
  final n = text.length;
  final factor = n <= 55
      ? 1.0
      : n <= 130
      ? 0.8
      : n <= 220
      ? 0.66
      : n <= 340
      ? 0.56
      : 0.48;
  return base.copyWith(
    fontSize:
        base.fontSize! *
        factor *
        (MediaQuery.sizeOf(context).shortestSide >= 600 ? 1.22 : 1.0),
    height: factor >= 0.8 ? 1.14 : 1.22,
  );
}

/// One screen of the Spotlight feed: an overline, the line set large in
/// the reading font, then who said it. Actions live in the
/// [SpotlightRail]. Long-press opens the action sheet.
class SpotlightEntry extends ConsumerWidget {
  final ThreadMessage message;

  /// Small mono label above the line ("QUOTE OF THE DAY").
  final String? eyebrow;

  /// Extra line under the sender ("Movie · 1994").
  final String? detail;

  /// Tapping the line (not the sender). Null: the line isn't tappable.
  final VoidCallback? onTap;

  /// Under the sender, such as a link to the week's story.
  final Widget? footer;

  const SpotlightEntry({
    super.key,
    required this.message,
    this.eyebrow,
    this.detail,
    this.onTap,
    this.footer,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.q;
    final qt = context.qt;
    final m = message;
    ActivityService.instance.markViewed(m.kind.name, m.itemId);
    final scene = m.scene;
    final insets = _StageInsets.of(context);

    final style = spotlightStyle(context, m.text);
    Widget line({required bool tight}) {
      final text = BalancedText(
        m.text,
        // A long line on a short screen steps down so its sender still fits.
        style: tight && m.text.length > 180
            ? style.copyWith(fontSize: (style.fontSize ?? 20) * .9)
            : style,
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
      );
      if (scene == null || !scene.isSpoiler) return text;
      return SpoilerBubble(
        hidden: isSpoilerHidden(ref, scene),
        onReveal: () =>
            ref.read(revealedSpoilersProvider.notifier).reveal(scene.id),
        radius: BorderRadius.circular(12),
        child: text,
      );
    }

    final tappableSender = m.kind != MessageKind.fact;
    final attribution = MergeSemantics(
      child: Semantics(
        button: tappableSender,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: tappableSender ? () => openSender(context, m) : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  m.kind == MessageKind.fact ? 'Quotely' : m.sender,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: qt.rowTitle,
                ),
                if (_detail(m) case final d?) ...[
                  const SizedBox(height: 3),
                  Text(
                    d,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: qt.meta,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    // Screen readers walk the children in reading order: the eyebrow, the
    // line, then who said it (a button to their page).
    return Semantics(
      container: true,
      onLongPressHint: 'More actions',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPress: () {
          HapticFeedback.mediumImpact();
          showMessageActions(context, ref, m);
        },
        child: Padding(
          padding: EdgeInsets.only(
            bottom: insets == null
                ? 0
                : insets.dots +
                      insets.actions +
                      (scene == null ? insets.lake : 0),
          ),
          child: LayoutBuilder(
            builder: (context, box) {
              // A poster needs more room before the page can be generous.
              final poster = scene?.posterUrl?.isNotEmpty == true;
              final compact = box.maxHeight < (poster ? 400 : 350);
              final gap = compact ? 10.0 : 21.0;
              return AlpineArrival(
                child: Center(
                  child: SingleChildScrollView(
                    primary: false,
                    padding: EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: compact ? 6 : 16,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (scene != null &&
                            scene.posterUrl?.isNotEmpty == true) ...[
                          ExcludeSemantics(
                            child: Transform.rotate(
                              angle: -.055,
                              child: QPoster(
                                url: scene.posterUrl,
                                width: compact ? 54 : 76,
                                height: compact ? 80 : 112,
                                radius: 10,
                              ),
                            ),
                          ),
                          SizedBox(height: gap),
                        ],
                        if (eyebrow != null) ...[
                          Text(
                            eyebrow!.toUpperCase(),
                            textAlign: TextAlign.center,
                            style: qt.overline.copyWith(
                              color: t.acc,
                              letterSpacing: 1.7,
                            ),
                          ),
                          SizedBox(height: gap),
                        ],
                        line(tight: compact),
                        SizedBox(height: gap),
                        Container(width: 30, height: 2, color: t.acc),
                        SizedBox(height: gap * .75),
                        attribution,
                        if (footer != null) ...[
                          const SizedBox(height: 14),
                          footer!,
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  String? _detail(ThreadMessage m) {
    if (detail != null) return detail;
    return switch (m.kind) {
      MessageKind.quote =>
        m.quote!.tags.isEmpty ? null : _cap(m.quote!.tags.first),
      MessageKind.scene => '${m.scene!.titleName} · ${m.scene!.chipMeta}',
      MessageKind.fact => m.fact!.aiFactCategory,
    };
  }

  static String _cap(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

/// The horizontal action strip below the Spotlight feed:
/// Save, Share, More, and optionally Ask.
class SpotlightRail extends ConsumerWidget {
  final ThreadMessage? message;
  final VoidCallback? onAsk;

  /// The entry's overline ("Quote of the day"), reused on the share card.
  final String? eyebrow;

  const SpotlightRail({
    super.key,
    required this.message,
    this.onAsk,
    this.eyebrow,
  });

  static const height = 64.0;

  /// Nothing to act on: the strip folds away.
  bool get isEmpty => message == null && onAsk == null;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = message;
    final saved = m != null && watchIsSaved(ref, m);
    return SizedBox(
      height: height,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          if (m != null) ...[
            _RailButton(
              icon: saved
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              label: saved ? 'Saved' : 'Save',
              color: saved ? context.q.acc : context.q.ink,
              onTap: () {
                HapticFeedback.lightImpact();
                toggleSaved(ref, m);
              },
            ),
            _RailButton(
              icon: kShareIcon,
              label: 'Share',
              onTap: () => shareMessage(context, m, eyebrow: eyebrow),
            ),
          ],
          if (onAsk != null)
            _RailButton(
              icon: Icons.auto_awesome_outlined,
              label: 'Ask',
              onTap: onAsk!,
            ),
          if (m != null)
            _RailButton(
              icon: Icons.more_horiz_rounded,
              label: 'More',
              onTap: () => showMessageActions(context, ref, m),
            ),
        ],
      ),
    );
  }
}

class _RailButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  const _RailButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        pressedScale: 0.9,
        child: SizedBox(
          width: (MediaQuery.sizeOf(context).width / 4.6).clamp(52.0, 86.0),
          height: SpotlightRail.height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // The saved state leads, then the heart pops into its resting size.
              AnimatedSwitcher(
                duration: context.reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 230),
                transitionBuilder: (child, a) => ScaleTransition(
                  scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
                  child: child,
                ),
                child: Icon(
                  icon,
                  key: ValueKey(icon),
                  size: 24,
                  color: color ?? context.q.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                textScaler: MediaQuery.textScalerOf(
                  context,
                ).clamp(maxScaleFactor: 1.45),
                style: context.qt.caption.copyWith(
                  fontSize: 12,
                  color: context.q.mute,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What the [ReadingStage] draws over the bottom of its pages. The pager
/// itself never changes size, so nothing jumps halfway through a swipe;
/// each page keeps clear of only the parts that show with it.
class _StageInsets extends InheritedWidget {
  /// The page dots.
  final double dots;

  /// The action strip.
  final double actions;

  /// The lake.
  final double lake;

  const _StageInsets({
    required this.dots,
    required this.actions,
    required this.lake,
    required super.child,
  });

  static _StageInsets? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_StageInsets>();

  @override
  bool updateShouldNotify(_StageInsets old) =>
      dots != old.dots || actions != old.actions || lake != old.lake;
}

/// Keeps a page that isn't a [SpotlightEntry] clear of the stage's chrome.
/// [actions] is false for pages that show without the action strip, and
/// [lake] is true for ones standing in for a line.
class StagePadding extends StatelessWidget {
  final Widget child;
  final bool actions;
  final bool lake;

  const StagePadding({
    super.key,
    required this.child,
    this.actions = true,
    this.lake = false,
  });

  @override
  Widget build(BuildContext context) {
    final insets = _StageInsets.of(context);
    if (insets == null) return child;
    return Padding(
      padding: EdgeInsets.only(
        bottom:
            insets.dots +
            (actions ? insets.actions : 0) +
            (lake ? insets.lake : 0),
      ),
      child: child,
    );
  }
}

/// The reading layout: a header, full-height vertical pages, and over their
/// foot the lake, the page dots and the action strip.
class ReadingStage extends ConsumerStatefulWidget {
  final Widget header, pages;
  final SpotlightRail actions;
  final int index, count;
  final String? poster;

  /// The current page is a line that sits over the lake.
  final bool scenic;

  /// Any page here may sit over the lake, so lines leave room for it.
  final bool lake;

  const ReadingStage({
    super.key,
    required this.header,
    required this.pages,
    required this.actions,
    this.index = 0,
    this.count = 0,
    this.poster,
    this.scenic = true,
    this.lake = true,
  });

  static const dotsHeight = 18.0;

  @override
  ConsumerState<ReadingStage> createState() => _ReadingStageState();
}

class _ReadingStageState extends ConsumerState<ReadingStage> {
  final _drift = ValueNotifier<double>(0);

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification event) {
    final metrics = event.metrics;
    if (metrics is PageMetrics &&
        metrics.axis == Axis.vertical &&
        !context.reduceMotion) {
      final page = metrics.page ?? 0;
      final drift = event is ScrollEndNotification
          ? 0.0
          : 2 * (page - page.round()).abs();
      // Turning the screen mid-swipe scrolls during layout, when nothing may
      // ask for a rebuild: the lake catches up on the next frame.
      if (SchedulerBinding.instance.schedulerPhase ==
          SchedulerPhase.persistentCallbacks) {
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (mounted) _drift.value = drift;
        });
      } else {
        _drift.value = drift;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final style = ref.watch(appearanceProvider.select((a) => a.backdrop));
    final ReadingStage(:index, :count, :poster, :actions) = widget;
    final alpine = style == BackdropStyle.alpine;
    final dots = count > 1 ? ReadingStage.dotsHeight : 0.0;
    final duration = context.reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 240);

    return LayoutBuilder(
      builder: (context, box) {
        // Beside a side rail nothing else keeps clear of the system bar.
        final bar = MediaQuery.paddingOf(context).bottom;
        final foot = dots + SpotlightRail.height + bar;
        final room = Size(box.maxWidth, box.maxHeight - foot);
        final fits = alpine && widget.lake && room.height >= 440;
        final scenic = fits && widget.scenic;
        final lake = fits ? AlpineSky.extent(room) : 0.0;

        return Stack(
          fit: StackFit.expand,
          children: [
            // The lake fades with the page that owns it. While it shows, the
            // swipe leads: a small drift peaks halfway between pages and
            // settles at zero on either page or on a cancelled swipe.
            AnimatedSwitcher(
              duration: duration,
              transitionBuilder: fadeSwap,
              layoutBuilder: (current, previous) => Stack(
                fit: StackFit.expand,
                children: [...previous, ?current],
              ),
              child: scenic
                  ? Padding(
                      key: const ValueKey('lake'),
                      padding: EdgeInsets.only(bottom: foot),
                      child: ClipRect(
                        child: ValueListenableBuilder<double>(
                          valueListenable: _drift,
                          child: const AlpineSky(vivid: true),
                          builder: (context, drift, sky) => context.reduceMotion
                              ? sky!
                              : Transform.scale(
                                  scale: 1.024,
                                  child: Transform.translate(
                                    offset: Offset(
                                      0,
                                      -drift * room.height * .008,
                                    ),
                                    child: sky,
                                  ),
                                ),
                        ),
                      ),
                    )
                  : style == BackdropStyle.poster && poster != null
                  ? SpotlightBackdrop(
                      key: ValueKey(poster),
                      tint: context.q.bg,
                      imageUrl: poster,
                    )
                  : const SizedBox.expand(key: ValueKey('page')),
            ),
            SafeArea(
              bottom: false,
              child: ThreadColumn(
                child: Column(
                  children: [
                    widget.header,
                    Expanded(
                      child: _StageInsets(
                        dots: dots,
                        actions: SpotlightRail.height + bar,
                        lake: lake,
                        child: NotificationListener<ScrollNotification>(
                          onNotification: _onScroll,
                          // Pages pass out of sight at the dots, so the foot
                          // can show the page's own background.
                          child: ClipRect(
                            clipper: _FootClipper(
                              dots +
                                  bar +
                                  (actions.isEmpty ? 0 : SpotlightRail.height),
                            ),
                            child: widget.pages,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              // The lake runs out into the page colour; other pages keep
              // their tint right down to the navigation.
              child: AnimatedContainer(
                duration: duration,
                color: context.q.bg.withValues(alpha: scenic ? 1 : 0),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (count > 1) _PageDots(index: index, count: count),
                      // Folds away under a page with nothing to act on; the
                      // dots ride down with it.
                      AnimatedSize(
                        duration: duration,
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        child: actions.isEmpty
                            ? const SizedBox(width: double.infinity)
                            : actions,
                      ),
                      SizedBox(height: bar),
                    ],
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

/// Cuts [foot] off the bottom.
class _FootClipper extends CustomClipper<Rect> {
  final double foot;
  const _FootClipper(this.foot);

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, 0, size.width, size.height - foot);

  @override
  bool shouldReclip(_FootClipper old) => old.foot != foot;
}

class _PageDots extends StatelessWidget {
  final int index, count;
  const _PageDots({required this.index, required this.count});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Item ${index + 1} of $count',
    child: SizedBox(
      height: ReadingStage.dotsHeight,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (int i = 0; i < count; i++)
            // The new page marker grows while the old one recedes.
            AnimatedContainer(
              duration: context.reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 190),
              curve: Curves.easeOutCubic,
              margin: const EdgeInsets.symmetric(horizontal: 5),
              width: i == index ? 24 : 7,
              height: i == index ? 3 : 7,
              decoration: BoxDecoration(
                color: i == index ? context.q.acc : context.q.line,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
        ],
      ),
    ),
  );
}

/// Background behind the feed: nothing extra (the [PageBackdrop] shows
/// through), or a poster washed into
/// the page colour so type stays readable on top.
class SpotlightBackdrop extends StatelessWidget {
  final Color tint;
  final String? imageUrl;

  const SpotlightBackdrop({super.key, required this.tint, this.imageUrl});

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    // The switcher's default Stack hands children loose constraints; the
    // layout builder makes both backdrops fill the screen.
    return AnimatedSwitcher(
      transitionBuilder: fadeSwap,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      duration: context.reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 450),
      child: url == null || url.isEmpty
          ? const SizedBox.shrink(key: ValueKey('none'))
          : PosterWash(key: ValueKey(url), url: url),
    );
  }
}

/// A poster blurred to pure colour and washed into the page colour, so type
/// stays readable on top. The Scenes look; [PageBackdrop] uses it for every
/// screen with the day's scene poster.
class PosterWash extends StatelessWidget {
  final String url;

  const PosterWash({super.key, required this.url});

  @override
  Widget build(BuildContext context) {
    final t = context.q;
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: t.bg),
        ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
          child: CachedNetworkImage(
            imageUrl: url,
            fit: BoxFit.cover,
            httpHeaders: kImageHeaders,
            memCacheWidth: 200,
            fadeInDuration: const Duration(milliseconds: 300),
            errorWidget: (_, _, _) => const SizedBox.shrink(),
          ),
        ),
        ColoredBox(color: t.bg.withValues(alpha: t.isDark ? 0.87 : 0.85)),
      ],
    );
  }
}

/// The app's background, per Appearance → Background:
/// - Alpine: section-specific washes, with the lake reserved for Today.
/// - Poster: the day's scene poster as a [PosterWash] (the Scenes look);
///   with no scene today, the last poster shown or a seed title's poster,
///   and Glow until one is known;
/// - Glow: the page colour with soft gradients of the day's hue;
/// - Plain: the page colour.
/// Every screen sits on this (the tab shell, [ThreadPage] and the
/// full-screen flows), so it is opaque and paints [child] on top.
class PageBackdrop extends ConsumerWidget {
  final Widget? child;

  final JournalSection section;
  const PageBackdrop({
    super.key,
    this.child,
    this.section = JournalSection.detail,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = ref.watch(appearanceProvider.select((a) => a.backdrop));
    // One tree shape for every style: changing the style, or the poster
    // arriving, swaps only the bottom layer. A different shape remounted
    // [child], resetting the whole screen below it (scroll, feed position).
    return Stack(
      fit: StackFit.expand,
      children: [_layer(context, ref, style), child ?? const SizedBox.expand()],
    );
  }

  Widget _layer(BuildContext context, WidgetRef ref, BackdropStyle style) {
    final t = context.q;
    if (style == BackdropStyle.alpine) return JournalPaper(section);
    if (style == BackdropStyle.plain) return ColoredBox(color: t.bg);
    if (style == BackdropStyle.poster) {
      final url = _posterUrl(ref);
      if (url != null && url.isNotEmpty) {
        // Crossfades when today's poster replaces the fallback.
        return SpotlightBackdrop(tint: t.bg, imageUrl: url);
      }
    }
    return DayGlow(day: DateTime.now());
  }
}

/// The page colour with soft gradients of [day]'s hue: the Glow background.
/// The home-screen widgets draw the same thing natively (WidgetArt.kt,
/// QuotelyWidgetShared.swift); keep them in step.
class DayGlow extends StatelessWidget {
  final DateTime day;

  const DayGlow({super.key, required this.day});

  @override
  Widget build(BuildContext context) {
    final t = context.q;
    final hue = t.glowFor(day);
    // Dark pages need less opacity for the same visible lift.
    final k = t.isDark ? 0.34 : 0.5;
    RadialGradient glow(Alignment center, double radius, double strength) =>
        RadialGradient(
          center: center,
          radius: radius,
          colors: [
            hue.withValues(alpha: strength * k),
            hue.withValues(alpha: strength * k * 0.45),
            hue.withValues(alpha: 0),
          ],
          stops: const [0, 0.5, 1],
        );
    return DecoratedBox(
      decoration: BoxDecoration(color: t.bg),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: glow(const Alignment(1.0, -1.0), 1.6, 1.0),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: glow(const Alignment(-1.1, 1.0), 1.4, 0.7),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

/// Today's scene poster, else the last one shown, else a seed title's
/// poster for the day ([fallbackPosterProvider]).
String? _posterUrl(WidgetRef ref) {
  final today = ref.watch(sceneOfTheDayProvider).value?.sceneQuote.posterUrl;
  if (today != null && today.isNotEmpty) {
    rememberBackdropPoster(today);
    return today;
  }
  return ref.watch(fallbackPosterProvider).value;
}

/// Small "3 / 7" position marker for the top of the feed.
class SpotlightCounter extends StatelessWidget {
  final int index;
  final int total;

  const SpotlightCounter({super.key, required this.index, required this.total});

  @override
  Widget build(BuildContext context) {
    if (total <= 0) return const SizedBox.shrink();
    return Text(
      '${index + 1} / $total',
      style: context.qt.overline.copyWith(color: context.q.ink),
    );
  }
}
