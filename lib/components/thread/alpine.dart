import 'package:material_ui/material_ui.dart';
import '../../theme/app_theme.dart';

/// Section identity is independent of route order and the preferred accent.
enum JournalSection {
  today(0xffe58256),
  scenes(0xff9967cd),
  saved(0xffe39a3d),
  people(0xff379e89),
  facts(0xff697fdb),
  settings(0xff559e95),
  search(0xff7081d2),
  reminders(0xffe39854),
  support(0xffdc6380),
  detail(0xffba7798);

  final int pigment;
  const JournalSection(this.pigment);
  Color tint(BuildContext context) =>
      Color.lerp(Color(pigment), context.q.surf, context.q.isDark ? 0.18 : 0)!;
  String artwork(BuildContext context) =>
      'assets/brand/app/${this == JournalSection.today ? "detail" : name}-${context.q.isDark ? 'night' : 'day'}.png';
}

class JournalPaper extends StatelessWidget {
  final JournalSection section;
  const JournalPaper(this.section, {super.key});
  @override
  Widget build(BuildContext context) {
    final t = context.q;
    final ink = section.tint(context);
    return AnimatedContainer(
      duration: context.reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 290),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0, .49, 1],
          colors: [
            Color.alphaBlend(
              ink.withValues(alpha: t.isDark ? 0.21 : .19),
              t.bg,
            ),
            t.bg,
            Color.alphaBlend(ink.withValues(alpha: .08), t.bg),
          ],
        ),
      ),
    );
  }
}

/// Keep the illustration entirely below the reading area. Wide screens
/// expose more of the forest, while the disc always stays circular.
class AlpineSky extends StatelessWidget {
  final bool vivid;

  /// The lake's height; by default a share of the space.
  final double? lake;
  const AlpineSky({super.key, this.vivid = false, this.lake});

  /// Width over height of the lake picture.
  static const _aspect = 4.8;

  /// The lake's height in a space of [size]: a share of the height, and on a
  /// wide screen enough to show the whole picture, or the disc loses its top.
  static double extent(Size size) {
    final share = (size.height * .29).clamp(0.0, 245.0);
    final whole = size.width / _aspect;
    return whole <= share ? share : whole.clamp(share, size.height * .38);
  }

  @override
  Widget build(BuildContext context) {
    if (!vivid) return const JournalPaper(JournalSection.detail);
    final t = context.q;
    return LayoutBuilder(
      builder: (context, box) {
        final h = lake ?? extent(box.biggest);
        return Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color.alphaBlend(t.acc.withValues(alpha: .13), t.bg),
                    t.bg,
                  ],
                  stops: const [0, .62],
                ),
              ),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: h,
              child: ColoredBox(
                color: t.bg,
                child: Image.asset(
                  'assets/brand/app/lake-${t.isDark ? 'night' : 'day'}.png',
                  fit: BoxFit.cover,
                  alignment: Alignment.bottomCenter,
                  filterQuality: FilterQuality.medium,
                  excludeFromSemantics: true,
                  gaplessPlayback: true,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// A new reading settles into place once. Rebuilds keep the finished frame.
class AlpineArrival extends StatelessWidget {
  final Widget child;
  const AlpineArrival({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    if (context.reduceMotion) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 310),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (_, v, child) => Transform.translate(
        offset: Offset(0, 12 * (1 - v)),
        child: Opacity(alwaysIncludeSemantics: true, opacity: v, child: child),
      ),
    );
  }
}
