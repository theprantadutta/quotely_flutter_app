import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../theme/app_theme.dart';
import 'alpine.dart';
import 'q_layout.dart' show kThreadMaxWidth;

/// An illustrated strip on roomy pages, a small landscape in compact headers.
/// Non-Alpine backgrounds retain their original illustrations.
class ChapterHeading extends ConsumerWidget {
  final JournalSection section;
  final Widget Function(Widget? inset) heading;
  final bool showIcon;
  final bool panoramic;
  const ChapterHeading({
    super.key,
    required this.section,
    required this.heading,
    this.showIcon = true,
    this.panoramic = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alpine = ref.watch(
      appearanceProvider.select((s) => s.backdrop == BackdropStyle.alpine),
    );
    final size = MediaQuery.sizeOf(context);
    final room =
        size.height -
        MediaQuery.viewInsetsOf(context).bottom -
        MediaQuery.paddingOf(context).vertical;
    final large = MediaQuery.textScalerOf(context).scale(14) > 20;
    if (!alpine) {
      return heading(
        showIcon
            ? Image.asset(
                section.artwork(context),
                width: 70,
                height: 60,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
              )
            : null,
      );
    }
    if (!panoramic || room < 680 || large) {
      return heading(showIcon ? _Landscape(section, small: true) : null);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [heading(null), _Landscape(section), const SizedBox(height: 8)],
    );
  }
}

class _Landscape extends StatelessWidget {
  final JournalSection section;
  final bool small;
  const _Landscape(this.section, {this.small = false});
  @override
  Widget build(BuildContext context) {
    final height = small
        ? 54.0
        : (MediaQuery.sizeOf(context).height * .082).clamp(56.0, 102.0);
    final art = CustomPaint(painter: _View(section, context.q.isDark, small));
    final wide = MediaQuery.sizeOf(context).width > kThreadMaxWidth;
    return IgnorePointer(
      child: RepaintBoundary(
        child: SizedBox(
          width: small ? 76 : double.infinity,
          height: height,
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                Colors.white,
                Colors.white,
                Colors.transparent,
              ],
              stops: [0, .17, .79, 1],
            ).createShader(r),
            child: small
                ? ClipRRect(borderRadius: BorderRadius.circular(16), child: art)
                : wide
                // The column ends before the screen does: no hard sides.
                ? ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (r) => const LinearGradient(
                      colors: [
                        Colors.transparent,
                        Colors.white,
                        Colors.white,
                        Colors.transparent,
                      ],
                      stops: [0, .06, .94, 1],
                    ).createShader(r),
                    child: art,
                  )
                : art,
          ),
        ),
      ),
    );
  }
}

enum _Place { coast, forest, village, stars }

/// Geometry is measured in units of the strip height so the disc and
/// landmarks keep their proportions when the viewport changes.
class _View extends CustomPainter {
  final JournalSection section;
  final bool night, small;
  const _View(this.section, this.night, this.small);
  _Place get place => switch (section) {
    JournalSection.scenes || JournalSection.reminders => _Place.coast,
    JournalSection.people || JournalSection.support => _Place.village,
    JournalSection.facts || JournalSection.search => _Place.stars,
    _ => _Place.forest,
  };

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width * 100 / size.height;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.height / 100);
    final sky = night
        ? const [0xff282348, 0xff544579, 0xffbb7886]
        : switch (place) {
            _Place.coast => const [0xfffff0dd, 0xffffcfac, 0xfff28c75],
            _Place.forest => const [0xffffefd8, 0xffffd98d, 0xfff2a978],
            _Place.village => const [0xffe5f1ef, 0xfff9dbb7, 0xffffad80],
            _Place.stars => const [0xffd9e3ff, 0xffe6c9ec, 0xffffb594],
          };
    final hills = night
        ? const [0xff695688, 0xff443b6a, 0xff26233f, 0xff191931]
        : switch (place) {
            _Place.coast => const [
              0xffda8582,
              0xffa45c76,
              0xff53436a,
              0xff302b4c,
            ],
            _Place.forest => const [
              0xffd69c69,
              0xff808c73,
              0xff386365,
              0xff203c4c,
            ],
            _Place.village => const [
              0xffd58b7c,
              0xff986679,
              0xff544660,
              0xff36334b,
            ],
            _Place.stars => const [
              0xffbd86a1,
              0xff876992,
              0xff494a7c,
              0xff272948,
            ],
          };
    final brush = Paint();
    void rect(double x, double y, double dx, double dy, int c) =>
        canvas.drawRect(Rect.fromLTWH(x, y, dx, dy), brush..color = Color(c));
    void dot(double x, double y, double r, int c) =>
        canvas.drawCircle(Offset(x, y), r, brush..color = Color(c));
    void shape(int c, List<double> points) {
      final p = Path()..moveTo(points[0], points[1]);
      for (int i = 2; i < points.length; i += 2) {
        p.lineTo(points[i], points[i + 1]);
      }
      canvas.drawPath(p..close(), brush..color = Color(c));
    }

    final bounds = Rect.fromLTWH(0, 0, w, 100);
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: sky.map((v) => Color(v)).toList(),
          stops: const [0, .46, .8],
        ).createShader(bounds),
    );
    final rng = math.Random(place.index + 81);
    final x =
        w *
        (place == _Place.village ? (small ? .71 : .57) : (small ? .31 : .39));
    final land = w * (place == _Place.village ? .30 : .69);
    final sun = night ? 0xffffe7b6 : 0xffef6045;
    final ink = hills.last;
    if (night) {
      for (var i = 0; i < w / 7; i++) {
        final sx = rng.nextDouble() * w, sy = 9 + rng.nextDouble() * 43;
        final r = rng.nextDouble() * .8 + .25;
        dot(sx, sy, r, 0xffffefcf);
        if (i % 9 == 0) {
          shape(0xffffeccc, [
            sx - 2,
            sy,
            sx - .45,
            sy - .5,
            sx,
            sy - 3,
            sx + .45,
            sy - .5,
            sx + 2,
            sy,
            sx + .45,
            sy + .5,
            sx,
            sy + 3,
            sx - .45,
            sy + .5,
          ]);
        }
      }
    } else {
      for (var i = 0; i < 3; i++) {
        final bx = x - 24 - i * 10, by = 32.0 + (i == 1 ? -6 : i * 2);
        shape(hills[2], [bx - 5, by - 2, bx, by, bx + 5, by - 2, bx, by + 1.7]);
      }
    }
    final light = Offset(x, 34);
    canvas.drawCircle(
      light,
      38,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Color(sun).withValues(alpha: .37),
            Color(sun).withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: light, radius: 38)),
    );
    dot(x, 34, 15, sun);
    for (int i = 0; i < 3; i++) {
      final p = Path()..moveTo(0, 96);
      for (double a = 0; a <= w + 2; a += 2) {
        final u = a + i * 41;
        final ridge =
            57.0 +
            i * 9 +
            math.sin(u * .04) * 8 +
            math.cos(u * .093) * 4 +
            math.sin(u * .29) * 1.5 -
            15 * (2 * a / w - 1).abs();
        p.lineTo(a, math.max(ridge, 55 + i * 8 - (a - x).abs() * .24));
      }
      canvas.drawPath(
        p
          ..lineTo(w, 100)
          ..lineTo(0, 100)
          ..close(),
        brush..color = Color(hills[i]),
      );
    }
    final water = place == _Place.coast || place == _Place.forest;
    if (water) {
      rect(0, 71, w, 29, night ? 0xff59537f : 0xff9ccac9);
      for (int i = 0; i < 25; i++) {
        final y = 72 + rng.nextDouble() * 20;
        rect(
          x + rng.nextDouble() * 21 - 14,
          y,
          3 + rng.nextDouble() * 12,
          .84,
          night ? 0xffffceab : 0xffff9165,
        );
      }
    }
    void pine(double a, double y, double h) {
      for (int i = 0; i < 3; i++) {
        final b = y - h * .26 * i, r = h * (.19 - i * .032);
        shape(ink, [a - r, b, a, b - h * .5, a + r, b]);
      }
    }

    for (final side in [-1, 1]) {
      final edge = side < 0 ? 0.0 : w;
      final reach = side < 0 ? w * .23 : w * .52;
      final shore = Path()..moveTo(edge, 51);
      for (double u = 0; u <= reach; u += 1) {
        final fraction = u / reach;
        final y =
            52 +
            32 * fraction +
            2 * math.sin(u * .13) +
            1.4 * math.sin(u * .31);
        shore.lineTo(edge - side * u, y);
      }
      shore
        ..lineTo(edge - side * reach * .38, 94)
        ..lineTo(edge, 100)
        ..close();
      canvas.drawPath(shore, brush..color = Color(ink));
      if (place != _Place.coast) {
        for (var i = 0; i < reach * .3; i++) {
          final f = rng.nextDouble() * .62;
          pine(
            edge - side * reach * f,
            58 + f * 32,
            (1 - f) * (9 + rng.nextDouble() * 29),
          );
        }
      }
    }
    const glow = 0xffffd18c;
    final wall = night ? 0xff686188 : 0xffffe8c5;
    void house(double a, double y, double h) {
      rect(a - h * .62, y - h, h * 1.24, h, wall);
      shape(ink, [a - h * .85, y - h, a, y - h * 1.63, a + h * .85, y - h]);
      rect(a - h * .29, y - h * .67, h * .3, h * .46, night ? glow : ink);
      rect(a + h * .18, y - h * .67, h * .25, h * .46, night ? glow : ink);
    }

    // Anchor each building to its ridge even at a very wide aspect ratio.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(land, 72),
        width: place == _Place.village ? 98 : 68,
        height: 18,
      ),
      brush..color = Color(ink),
    );
    switch (place) {
      case _Place.coast:
        shape(ink, [
          land - 36,
          75,
          land - 14,
          60,
          land + 17,
          58,
          land + 42,
          73,
        ]);
        shape(wall, [land - 9, 63, land - 5, 30, land + 5, 30, land + 9, 63]);
        rect(land - 6, 37, 12, 6, 0xffda5944);
        rect(land - 7, 49, 14, 6, 0xffda5944);
        rect(land - 6, 21, 12, 10, ink);
        rect(land - 4, 23, 8, 6, glow);
        rect(land - 9, 30, 18, 2, ink);
        shape(ink, [land - 8, 21, land, 14, land + 8, 21]);
        if (night) {
          shape(0x49fff7ce, [
            land - 4,
            23,
            land - (small ? 32 : 67),
            15,
            land - (small ? 32 : 67),
            37,
            land - 4,
            29,
          ]);
        }
      case _Place.forest:
        pine(land + 23, 68, 46);
        pine(land - 25, 71, 33);
        rect(land + 8, 37, 4, 17, ink);
        house(land, 69, 21);
      case _Place.village:
        for (int i = -2; i <= 2; i++) {
          house(
            land + i * 16,
            68.0 + i.abs() * 3,
            i == 0 ? 24 : 13 + rng.nextDouble() * 6,
          );
        }
        rect(land - 17, 37, 9, 23, ink);
        shape(ink, [land - 19, 38, land - 12, 19, land - 6, 38]);
        dot(land - 12, 43, 2.4, glow);
      case _Place.stars:
        dot(land, 55, 19, ink);
        rect(land - 20, 54, 40, 16, ink);
        rect(land - 21, 54, 42, 2, wall);
        shape(ink, [land - 8, 45, land - 29, 27, land - 22, 20, land - 3, 39]);
        for (int i = -1; i <= 1; i++) {
          rect(land + 8 * i - 2, 60, 4, 6, glow);
        }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_View old) =>
      old.section != section || old.night != night || old.small != small;
}
