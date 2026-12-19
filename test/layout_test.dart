import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quotely_flutter_app/components/thread/thread.dart';
import 'package:quotely_flutter_app/riverpods/backdrop_poster_provider.dart';
import 'package:quotely_flutter_app/riverpods/scene_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _page() => ProviderScope(
  overrides: [
    sceneOfTheDayProvider.overrideWith((ref) async => null),
    fallbackPosterProvider.overrideWith((ref) async => null),
  ],
  child: MaterialApp(
    theme: buildQuotelyTheme(Brightness.light, const AppearanceSettings()),
    home: const ThreadPage(
      title: 'Detail',
      showHeader: false,
      body: SizedBox.expand(key: Key('body')),
    ),
  ),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> sized(WidgetTester tester, Size size) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_page());
    await tester.pump();
  }

  testWidgets('tablets get a centred reading column, backdrop full-bleed', (
    tester,
  ) async {
    await sized(tester, const Size(1024, 1366));
    final body = tester.getRect(find.byKey(const Key('body')));
    expect(body.width, kThreadMaxWidth);
    expect(body.width, inInclusiveRange(640, 720));
    expect(body.center.dx, 512);
    expect(tester.getSize(find.byType(PageBackdrop)).width, 1024);
  });

  testWidgets('phones keep the full width', (tester) async {
    await sized(tester, const Size(412, 915));
    expect(tester.getSize(find.byKey(const Key('body'))).width, 412);
  });

  testWidgets('quick swipes past lake and card pages never collide', (
    tester,
  ) async {
    Future<void> show({required bool scenic}) => tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: buildQuotelyTheme(
            Brightness.light,
            const AppearanceSettings(),
          ),
          home: Scaffold(
            body: ReadingStage(
              header: const SizedBox(height: 60),
              pages: const SizedBox.expand(),
              actions: SpotlightRail(message: null, onAsk: () {}),
              scenic: scenic,
            ),
          ),
        ),
      ),
    );
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await show(scenic: true);
    await tester.pumpAndSettle();
    for (var i = 0; i < 6; i++) {
      await show(scenic: i.isOdd);
      await tester.pump(const Duration(milliseconds: 60));
      expect(tester.takeException(), isNull);
    }
    await tester.pumpAndSettle();
  });

  testWidgets('sideways rows grow with larger text', (tester) async {
    late double normal, large;
    Widget row(double scale, void Function(double) read) => MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(scale)),
      child: Builder(
        builder: (context) {
          read(textRowHeight(context, 100, 20));
          return const SizedBox();
        },
      ),
    );
    await tester.pumpWidget(row(1, (v) => normal = v));
    await tester.pumpWidget(row(1.5, (v) => large = v));
    expect(normal, 100);
    expect(large, greaterThanOrEqualTo(110));
  });

  testWidgets('turning the screen mid-swipe is safe', (tester) async {
    final pages = PageController();
    addTearDown(pages.dispose);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(601, 1007);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: buildQuotelyTheme(
            Brightness.light,
            const AppearanceSettings(),
          ),
          home: Scaffold(
            body: ReadingStage(
              header: const SizedBox(height: 60),
              pages: PageView(
                controller: pages,
                scrollDirection: Axis.vertical,
                children: const [SizedBox(), SizedBox(), SizedBox()],
              ),
              actions: SpotlightRail(message: null, onAsk: () {}),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final offset in [220.0, 470.0, 800.0]) {
      pages.jumpTo(offset);
      tester.view.physicalSize = const Size(1007, 601);
      await tester.pump();
      expect(tester.takeException(), isNull);
      pages.jumpTo(offset * .6);
      tester.view.physicalSize = const Size(601, 1007);
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
    await tester.pumpAndSettle();
  });
}
