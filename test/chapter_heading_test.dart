import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quotely_flutter_app/components/thread/thread.dart';

void main() {
  for (final brightness in Brightness.values) {
    for (final section in [
      JournalSection.scenes,
      JournalSection.saved,
      JournalSection.people,
      JournalSection.facts,
    ]) {
      testWidgets('Chapter art fits ${section.name} in $brightness', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        Future<double> measure(
          Size size, {
          double keyboard = 0,
          double scale = 1,
        }) async {
          tester.view.physicalSize = size;
          await tester.pumpWidget(
            ProviderScope(
              child: MaterialApp(
                theme: buildQuotelyTheme(
                  brightness,
                  const AppearanceSettings(),
                ),
                home: Scaffold(
                  body: MediaQuery(
                    data: MediaQueryData(
                      size: size,
                      viewInsets: EdgeInsets.only(bottom: keyboard),
                      textScaler: TextScaler.linear(scale),
                    ),
                    child: Column(
                      children: [
                        ScreenHeader(
                          title: section.name,
                          section: section,
                          subtitle: section == JournalSection.scenes
                              ? null
                              : 'Your personal library',
                          showIllustration: section != JournalSection.saved,
                          actions: [
                            for (
                              int i = 0;
                              i < (section == JournalSection.scenes ? 3 : 1);
                              i++
                            )
                              const SizedBox.square(dimension: 48),
                          ],
                        ),
                        const Expanded(child: SizedBox()),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text(section.name), findsOneWidget);
          return tester.getSize(find.byType(ScreenHeader)).height;
        }

        const phone = Size(360, 780);
        final full = await measure(phone);
        expect(full, inInclusiveRange(135, 165));
        expect(await measure(phone, keyboard: 330), lessThan(full));
        expect(await measure(const Size(360, 620)), lessThan(full));
        expect(await measure(const Size(800, 1280)), greaterThan(full));
        await measure(const Size(320, 568), scale: 2);
      });
    }
  }
}
