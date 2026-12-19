import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quotely_flutter_app/components/thread/thread.dart';

Widget _host(Widget child, {double width = 360, double textScale = 1}) =>
    MaterialApp(
      theme: buildQuotelyTheme(Brightness.light, const AppearanceSettings()),
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(width, 800),
          textScaler: TextScaler.linear(textScale),
        ),
        child: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    );

void main() {
  const names = [
    'Rumi',
    'George Orwell',
    'Marcus Tullius Cicero',
    'Martin Luther King Jr.',
    'Johann Wolfgang von Goethe',
    'The Lord of the Rings: The Return of the King',
    'Supercalifragilisticexpialidocious',
  ];

  for (final width in [320.0, 412.0, 800.0]) {
    for (final name in names) {
      testWidgets('"$name" fits at ${width.toInt()}px', (tester) async {
        await tester.pumpWidget(
          _host(
            BigNameHeader(
              name: name,
              overline: 'Anime',
              caption: 'Novelist, essayist, and journalist · 1903–1950',
              about: 'A long biography. ' * 20,
              actions: [
                InkPill(label: 'Follow', onTap: () {}),
                const HeaderFact('20 quotes'),
                HeaderLink(label: 'Wiki', onTap: () {}),
              ],
            ),
            width: width,
            textScale: 1.6,
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.text(name), findsOneWidget);
        expect(find.text('More'), findsOneWidget);
      });
    }
  }

  test('short names get the full display size, long ones step down', () {
    const base = TextStyle(fontFamily: kFontSerif, fontSize: 10);
    final short = BigNameHeader.fitSize('Rumi', base, 320);
    final long = BigNameHeader.fitSize('Johann Wolfgang von Goethe', base, 320);
    expect(short, greaterThan(long));
    expect(short, lessThanOrEqualTo(44));
    expect(long, greaterThanOrEqualTo(28));
  });

  testWidgets('the fact is muted and the link takes the accent', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        BigNameHeader(
          name: 'George Orwell',
          actions: [
            const HeaderFact('20 quotes'),
            HeaderLink(label: 'Wiki', onTap: () {}),
          ],
        ),
      ),
    );
    final q = tester.element(find.byType(BigNameHeader)).q;
    expect(tester.widget<Text>(find.text('20 QUOTES')).style!.color, q.mute);
    expect(tester.widget<Text>(find.text('Wiki')).style!.color, q.accInk);
  });

  for (final poster in [true, false]) {
    testWidgets('loading skeleton fits a short viewport (poster: $poster)', (
      tester,
    ) async {
      // A phone with the keyboard still up as the page opens.
      await tester.pumpWidget(
        MaterialApp(
          theme: buildQuotelyTheme(
            Brightness.light,
            const AppearanceSettings(),
          ),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                height: 300,
                child: DetailSkeleton(poster: poster),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    });
  }
}
