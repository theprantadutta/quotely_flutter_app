import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../components/thread/thread.dart';
import '../../constants/responsive.dart';
import 'bottom_destinations.dart';

/// Keep a single branch body across phone and tablet layouts.
class BottomNavigationLayout extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const BottomNavigationLayout({super.key, required this.navigationShell});

  void _onTap(int index) {
    HapticFeedback.selectionClick();
    navigationShell.goBranch(
      index,
      // Re-tapping the current tab returns to that tab's root.
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  Future<bool> _confirmExit(BuildContext context) async {
    return await showQSheet<bool>(
          context,
          builder: (sheet) => QSheetFrame(
            title: 'Leave Quotely?',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Today\u2019s picks will be here when you come back.',
                  style: sheet.qt.body,
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: SecondaryButton(
                        label: 'Stay',
                        onPressed: () => Navigator.of(sheet).pop(false),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: PrimaryButton(
                        label: 'Leave',
                        height: 52,
                        onPressed: () => Navigator.of(sheet).pop(true),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) {
    final wide = isTabletLandscape(context);
    final index = navigationShell.currentIndex;
    final nav = ThreadBottomNav(
      currentIndex: index,
      onTap: _onTap,
      vertical: wide,
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        // Back on a non-Today tab goes to Today first, like most apps.
        if (navigationShell.currentIndex != 0) {
          _onTap(0);
          return;
        }
        if (await _confirmExit(context)) {
          SystemChannels.platform.invokeMethod('SystemNavigator.pop');
        }
      },
      child: PageBackdrop(
        section: kTabDestinations[index].section,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Row(
            children: [
              if (wide) nav,
              Expanded(key: const ValueKey('branches'), child: navigationShell),
            ],
          ),
          bottomNavigationBar: wide ? null : nav,
        ),
      ),
    );
  }
}

/// A compact bottom bar or a side rail on tablets.
class ThreadBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  final bool vertical;

  const ThreadBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,

    this.vertical = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.q;
    final bg = t.surf;
    final active = t.acc;
    final muted = t.mute;
    final duration = context.reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 205);
    Widget item(int i) {
      final d = kTabDestinations[i];
      final selected = currentIndex == i;
      final color = selected ? active : muted;
      return Semantics(
        button: true,
        selected: selected,
        label: '${d.label} tab',
        excludeSemantics: true,
        child: Tooltip(
          message: d.tooltip,
          child: Pressable(
            onTap: () => onTap(i),
            child: SizedBox(
              height: vertical ? 60 : 64,
              child: Flex(
                direction: vertical ? Axis.horizontal : Axis.vertical,
                mainAxisAlignment: vertical
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,
                children: [
                  if (vertical) const SizedBox(width: 20),
                  // Selection lifts the icon first. The label follows in colour.
                  AnimatedScale(
                    scale: selected ? 1.1 : 1,
                    duration: duration,
                    curve: Curves.easeOutBack,
                    child: AnimatedContainer(
                      duration: duration,
                      width: vertical ? 30 : 40,
                      height: 28,
                      decoration: BoxDecoration(
                        color: selected ? t.accSoft : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(d.icon, size: 20, color: color),
                    ),
                  ),
                  SizedBox(width: vertical ? 10 : 0, height: 5),
                  Flexible(
                    child: AnimatedDefaultTextStyle(
                      duration: duration,
                      style: context.qt.label.copyWith(
                        fontSize: vertical ? 15 : 12,
                        color: color,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                      child: Text(
                        d.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final items = List.generate(kTabDestinations.length, item);
    return AnimatedContainer(
      duration: duration,
      decoration: BoxDecoration(
        color: bg,
        border: vertical ? null : Border(top: BorderSide(color: t.line)),
      ),
      child: SafeArea(
        top: vertical,
        child: vertical
            ? SizedBox(
                width: 142,
                child: Column(
                  children: [
                    const SizedBox(height: 32),
                    Text(
                      'Quotely',
                      style: context.qt.titlePush.copyWith(color: t.ink),
                    ),
                    const Spacer(),
                    ...items,
                    const Spacer(),
                  ],
                ),
              )
            : Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [for (final child in items) Expanded(child: child)],
                ),
              ),
      ),
    );
  }
}
