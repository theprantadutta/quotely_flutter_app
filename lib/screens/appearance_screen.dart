import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/thread/thread.dart';
import '../navigation/routes.dart';

class AppearanceScreen extends ConsumerWidget {
  static const kRouteName = Routes.appearance;
  const AppearanceScreen({super.key});

  Future<void> _confirmReset(BuildContext context, WidgetRef ref) async {
    final reset = await showQSheet<bool>(
      context,
      builder: (sheet) => QSheetFrame(
        title: 'Reset appearance?',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Theme, accent, text size, reading font, layout and background go back to their defaults.',
              style: sheet.qt.body,
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: SecondaryButton(
                    label: 'Cancel',
                    onPressed: () => Navigator.of(sheet).pop(false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: PrimaryButton(
                    label: 'Reset',
                    height: 52,
                    onPressed: () => Navigator.of(sheet).pop(true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (reset != true) return;
    await ref.read(appearanceProvider.notifier).reset();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Appearance reset to defaults')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appearanceProvider);
    final c = ref.read(appearanceProvider.notifier);
    final brightness = Theme.of(context).brightness;

    Widget section(String label, Widget child) => Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [SectionOverline(label), child],
      ),
    );

    return ThreadPage(
      section: JournalSection.settings,
      title: 'Appearance',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // Live preview: restyles instantly with accent, font and size.
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Stack(
              children: [
                Positioned.fill(
                  child: s.backdrop == BackdropStyle.alpine
                      ? const AlpineSky(vivid: true, lake: 136)
                      : const PageBackdrop(),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 24, 22, 144),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Well done is better than well said.',
                        textAlign: TextAlign.center,
                        style: context.qt.quoteHero,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Benjamin Franklin',
                        textAlign: TextAlign.center,
                        style: context.qt.rowTitle,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          section(
            'Theme',
            SegmentedPill<ThemeMode>(
              options: const [
                ChipOption(ThemeMode.light, 'Light'),
                ChipOption(ThemeMode.dark, 'Dark'),
                ChipOption(ThemeMode.system, 'System'),
              ],
              value: s.themeMode,
              onChanged: c.setThemeMode,
            ),
          ),
          section(
            'Accent',
            QCard(
              radius: 24,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final a in QAccent.values)
                    _Swatch(
                      color: QuotelyTokens.swatch(a, brightness),
                      label: a.label,
                      selected: a == s.accent,
                      onTap: () => c.setAccent(a),
                    ),
                ],
              ),
            ),
          ),
          section(
            'Text size',
            QCard(
              radius: 24,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Text(
                    'A',
                    style: context.qt.chip.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      value: s.quoteScale,
                      min: AppearanceSettings.minQuoteScale,
                      max: AppearanceSettings.maxQuoteScale,
                      divisions: 9,
                      label: '${(s.quoteScale * 100).round()}%',
                      semanticFormatterCallback: (v) =>
                          'Text size ${(v * 100).round()} percent',
                      onChanged: (v) {
                        HapticFeedback.selectionClick();
                        c.previewQuoteScale(v);
                      },
                      onChangeEnd: (_) => c.commitQuoteScale(),
                    ),
                  ),
                  Text(
                    'A',
                    style: context.qt.chip.copyWith(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          section(
            'Reading font',
            SegmentedPill<ReadingFont>(
              options: [
                for (final f in ReadingFont.values) ChipOption(f, f.label),
              ],
              value: s.readingFont,
              onChanged: c.setReadingFont,
              labelStyle: (f, base) => base.copyWith(
                fontFamily: f.family,
                fontWeight: f.weight,
                fontSize: f == ReadingFont.sans ? base.fontSize : 15,
              ),
            ),
          ),
          section(
            'Default layout',
            SegmentedPill<ThreadLayout>(
              options: const [
                ChipOption(ThreadLayout.thread, 'List'),
                ChipOption(ThreadLayout.cards, 'Cards'),
              ],
              value: s.layout,
              onChanged: c.setLayout,
            ),
          ),
          section(
            'Background',
            SegmentedPill<BackdropStyle>(
              options: [
                for (final b in BackdropStyle.values) ChipOption(b, b.label),
              ],
              value: s.backdrop,
              onChanged: c.setBackdrop,
            ),
          ),
          const SizedBox(height: 24),
          Center(
            child: QTextButton(
              label: 'Reset to defaults',
              onPressed: () => _confirmReset(context, ref),
            ),
          ),
        ],
      ),
    );
  }
}

/// 36px accent swatch; selected gets a 3px gap + 2px `acc` ring.
class _Swatch extends StatelessWidget {
  final Color color;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _Swatch({
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.q;
    return Semantics(
      selected: selected,
      button: true,
      label: '$label accent',
      excludeSemantics: true,
      child: HitTarget(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 46,
          height: 46,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? t.acc : Colors.transparent,
              width: 2,
            ),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ),
      ),
    );
  }
}
