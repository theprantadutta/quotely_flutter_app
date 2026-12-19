import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../theme/app_theme.dart';
import 'alpine.dart';
import 'chapter_heading.dart';
import 'q_controls.dart';
import 'q_pills.dart';
import 'spotlight.dart';

/// The reading column never stretches edge to edge on tablets: a
/// comfortable measure for the line, centred, with the backdrop full-bleed
/// around it. Wider than every phone, so it's a no-op there.
const double kThreadMaxWidth = 680;

/// Centers [child] in a column at most [kThreadMaxWidth] wide. The one
/// width cap for every screen: tab screens, the full-screen feeds (inside
/// their backdrop) and [ThreadPage].
class ThreadColumn extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const ThreadColumn({
    super.key,
    required this.child,
    this.maxWidth = kThreadMaxWidth,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// Fade for an [AnimatedSwitcher] that can return to a child while its old
/// copy is still fading. The default fade reuses the child's key, so going
/// A, B, A quickly throws "Duplicate keys found".
Widget fadeSwap(Widget child, Animation<double> animation) =>
    FadeTransition(opacity: animation, child: child);

/// Height for a sideways row that is [base] tall at the default text size,
/// where [text] of it is lines of text. Grows with larger text so labels
/// are never cut.
double textRowHeight(BuildContext context, double base, double text) {
  // Small type grows faster than large type on Android, so measure the
  // label size itself rather than scaling the whole block.
  const label = 12.0;
  final grow = MediaQuery.textScalerOf(context).scale(label) / label;
  return base + math.max(0, (text * (grow - 1)).ceilToDouble());
}

/// Softens a side of a sideways-scrolling row while more of it waits there,
/// where a [ThreadColumn] narrower than the screen would cut it at a hard line.
class RowEdgeFade extends StatefulWidget {
  final Widget child;

  /// Fades on every screen size, for rows inside a sheet.
  final bool always;

  const RowEdgeFade({super.key, required this.child, this.always = false});

  @override
  State<RowEdgeFade> createState() => _RowEdgeFadeState();
}

class _RowEdgeFadeState extends State<RowEdgeFade> {
  bool _before = false, _after = false;

  bool _update(ScrollMetrics m) {
    final before = m.extentBefore > 1, after = m.extentAfter > 1;
    if (before != _before || after != _after) {
      setState(() {
        _before = before;
        _after = after;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final fades =
        widget.always || MediaQuery.sizeOf(context).width > kThreadMaxWidth;
    const clear = Color(0x00000000), solid = Color(0xFF000000);
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _update(n.metrics),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (n) => _update(n.metrics),
        child: ShaderMask(
          // Kept in the tree so the row never loses its scroll position.
          blendMode: BlendMode.dstIn,
          shaderCallback: (rect) {
            final edge = (20 / rect.width).clamp(0.0, .5);
            return LinearGradient(
              colors: [
                fades && _before ? clear : solid,
                solid,
                solid,
                fades && _after ? clear : solid,
              ],
              stops: [0, edge, 1 - edge, 1],
            ).createShader(rect);
          },
          child: widget.child,
        ),
      ),
    );
  }
}

/// An illustrated masthead, with the art yielding space to larger text.
class ScreenHeader extends StatelessWidget {
  final JournalSection section;
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final bool showIllustration;
  const ScreenHeader({
    this.showIllustration = true,
    super.key,
    required this.section,
    required this.title,
    this.subtitle,
    this.actions = const [],
  });
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final show =
          showIllustration &&
          box.maxWidth >= 345 &&
          MediaQuery.textScalerOf(context).scale(14) < 18;
      return ChapterHeading(
        section: section,
        panoramic: true,
        showIcon: show,
        heading: (inset) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 10, 6),
          // Every tab's header is this tall, with or without its picture, so
          // what follows doesn't shift when the tab changes.
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(title, style: context.qt.titleScreen),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 4),
                        Text(subtitle!, style: context.qt.meta),
                      ],
                    ],
                  ),
                ),
                ?inset,
                ...actions,
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// The setup pages share the same illustrated heading within their scroll area.
class SetupHeading extends StatelessWidget {
  final JournalSection section;
  final String title;
  const SetupHeading({super.key, required this.section, required this.title});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final show =
          box.maxWidth >= 315 &&
          MediaQuery.textScalerOf(context).scale(14) < 18;
      return ChapterHeading(
        section: section,
        showIcon: show,
        heading: (inset) => Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(title, style: context.qt.titleScreen),
              ),
            ),
            if (inset != null) ...[const SizedBox(width: 12), inset],
          ],
        ),
      );
    },
  );
}

/// Back circle + title for pushed screens. [trailing] is an optional
/// circle action (⋯ or share).
class PushHeader extends StatelessWidget {
  final String? title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onBack;

  final JournalSection? section;
  const PushHeader({
    this.section,
    super.key,
    this.title,
    this.subtitle,
    this.trailing,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Row(
        children: [
          CircleIconButton(
            icon: Icons.arrow_back_rounded,
            semanticLabel: 'Back',
            onTap:
                onBack ??
                () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go('/home');
                  }
                },
          ),
          const SizedBox(width: 8),
          Expanded(
            child: title == null
                ? const SizedBox.shrink()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(title!, style: context.qt.titlePush),
                      ),
                      if (subtitle != null)
                        Text(subtitle!, style: context.qt.meta),
                    ],
                  ),
          ),
          if (section != null &&
              title != null &&
              trailing == null &&
              MediaQuery.sizeOf(context).width >= 355 &&
              MediaQuery.textScalerOf(context).scale(16) <= 19 &&
              MediaQuery.sizeOf(context).height > 520)
            ChapterHeading(
              section: section!,
              heading: (inset) => inset ?? const SizedBox.shrink(),
            ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Scaffold for pushed screens: `bg`, SafeArea, [PushHeader], a centered
/// column capped at [kThreadMaxWidth], and an optional sticky [bottom].
class ThreadPage extends StatelessWidget {
  final String? title;
  final String? subtitle;
  final Widget? trailing;
  final Widget body;
  final Widget? bottom;
  final bool showHeader;

  final JournalSection section;
  const ThreadPage({
    this.section = JournalSection.detail,
    super.key,
    this.title,
    this.subtitle,
    this.trailing,
    required this.body,
    this.bottom,
    this.showHeader = true,
  });

  @override
  Widget build(BuildContext context) {
    return PageBackdrop(
      section: section,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: bottom == null,
          child: ThreadColumn(
            child: Column(
              children: [
                if (showHeader)
                  PushHeader(
                    section: section,
                    title: title,
                    subtitle: subtitle,
                    trailing: trailing,
                  ),
                Expanded(child: body),
                if (bottom != null)
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: bottom!,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Reading surface with a quiet edge.
class QCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final Color? color;
  final VoidCallback? onTap;

  const QCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 22,
    this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? context.q.surf.withValues(alpha: .94),
        borderRadius: BorderRadius.circular(radius),
        border: color == null ? Border.all(color: context.q.line) : null,
      ),
      child: child,
    );
    return onTap == null ? card : Pressable(onTap: onTap, child: card);
  }
}

/// Rows grouped on one surface.
class GroupedList extends StatelessWidget {
  final List<Widget> children;
  final Color? color;

  const GroupedList({super.key, required this.children, this.color});

  @override
  Widget build(BuildContext context) {
    final t = context.q;
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) rows.add(Divider(height: 1, thickness: 1, color: t.line));
      rows.add(children[i]);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: color ?? t.surf,
        border: Border.all(color: t.line),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(children: rows),
    );
  }
}

/// A grouped-list row: title (+ NEW) and optional description, with a
/// trailing chevron, toggle, value or pill.
class GroupedRow extends StatelessWidget {
  final String title;
  final String? description;
  final Widget? trailing;
  final bool isNew;
  final bool chevron;
  final VoidCallback? onTap;
  final Color? titleColor;
  final Color? descriptionColor;

  const GroupedRow({
    super.key,
    required this.title,
    this.description,
    this.trailing,
    this.isNew = false,
    this.chevron = false,
    this.onTap,
    this.titleColor,
    this.descriptionColor,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.q;
    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: 15),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(
                      title,
                      style: context.qt.rowTitle.copyWith(
                        fontWeight: FontWeight.w700,
                        color: titleColor,
                      ),
                    ),
                    if (isNew) const NewBadge(),
                  ],
                ),
                if (description != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    description!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.qt.meta.copyWith(color: descriptionColor),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 12), trailing!],
          if (chevron) ...[
            const SizedBox(width: 8),
            Icon(Icons.chevron_right_rounded, size: 20, color: t.mute),
          ],
        ],
      ),
    );
    if (onTap == null) return content;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: content,
      ),
    );
  }
}
