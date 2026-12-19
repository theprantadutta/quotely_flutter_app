import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';

/// Opens a bottom sheet: raised surface, 28 top radius, drag handle, `scrim`
/// barrier. Capped at 90% of the screen, and never taller than the space
/// between the status bar and the keyboard.
Future<T?> showQSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool useRootNavigator = true,
}) {
  final t = context.q;
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: useRootNavigator,
    isScrollControlled: true,
    backgroundColor: t.surf,
    sheetAnimationStyle: context.reduceMotion
        ? AnimationStyle.noAnimation
        : const AnimationStyle(
            duration: Duration(milliseconds: 275),
            reverseDuration: Duration(milliseconds: 195),
          ),
    barrierColor: t.scrim,
    constraints: const BoxConstraints(maxWidth: 560),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) {
      final screen = MediaQuery.sizeOf(context).height;
      final keyboard = MediaQuery.viewInsetsOf(context).bottom;
      // The route strips the top padding, so ask the view for it.
      final view = View.of(context);
      final statusBar = view.viewPadding.top / view.devicePixelRatio;
      return Padding(
        padding: EdgeInsets.only(bottom: keyboard),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: max(
              0,
              min(screen * 0.9, screen - keyboard - statusBar - 12),
            ),
          ),
          child: builder(context),
        ),
      );
    },
  );
}

/// Handle + optional title + content, with the sheet's standard padding.
class QSheetFrame extends StatelessWidget {
  final String? title;
  final Widget child;
  final bool scrollable;

  /// Stays in view under the scrolling content: the sheet's buttons.
  final Widget? footer;

  const QSheetFrame({
    super.key,
    this.title,
    required this.child,
    this.scrollable = true,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.q;
    final body = Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Semantics(
              header: true,
              child: Text(title!, style: context.qt.sectionTitle),
            ),
            const SizedBox(height: 14),
          ],
          child,
        ],
      ),
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: t.line,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(height: 16),
            Flexible(
              child: scrollable ? SingleChildScrollView(child: body) : body,
            ),
            if (footer case final footer?)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                child: footer,
              ),
          ],
        ),
      ),
    );
  }
}

/// One row in an action sheet (Copy, Share as image, Add to collection…).
class SheetAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;

  const SheetAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.q;
    final color = destructive ? Theme.of(context).colorScheme.error : t.ink;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Row(
            children: [
              Icon(icon, size: 20, color: destructive ? color : t.mute),
              const SizedBox(width: 16),
              Text(
                label,
                style: context.qt.rowTitle.copyWith(
                  color: color,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
