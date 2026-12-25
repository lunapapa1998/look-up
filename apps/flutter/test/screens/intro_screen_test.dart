import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lookup/api/ecolog_api.dart';
import 'package:lookup/api/suitability_api.dart';
import 'package:lookup/models/discovery.dart';
import 'package:lookup/screens/app_shell.dart';
import 'package:lookup/screens/intro_gate.dart';
import 'package:lookup/screens/intro_screen.dart';
import 'package:lookup/services/location_service.dart';
import 'package:lookup/state/discovery_providers.dart';
import 'package:lookup/state/providers.dart';
import 'package:lookup/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _title = '위를 봐요.';
const _subtitle = '고개를 들면 여행이 시작됩니다.';
const _body = '새가 날아드는 낮부터\n'
    '별이 쏟아지는 밤까지\n'
    '모두 당신을 위해 펼쳐져 있어요.';
const _startLabel = '시작하기';

Future<void> _pumpIntro(
  WidgetTester tester, {
  VoidCallback? onStart,
  ObsMode? mode,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: mode == null ? null : AppTheme.themeFor(mode),
      home: IntroScreen(onStart: onStart),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('shows the brand copy and drops the old intro copy',
      (tester) async {
    await _pumpIntro(tester);

    expect(find.text(_title), findsOneWidget);
    expect(find.text(_subtitle), findsOneWidget);
    expect(find.text(_body), findsOneWidget);

    expect(find.text('LOOK UP'), findsNothing);
    expect(find.text('여행이 시작됩니다.'), findsNothing);
    expect(find.text('하늘을 보는 일이, 여행이 되도록.'), findsNothing);
    expect(find.textContaining('하늘을 따라 시작되는 여정'), findsNothing);
    expect(find.text('소셜 계정으로 3초 만에 시작하기'), findsNothing);
    expect(find.text('Kakao로 시작하기'), findsNothing);
    expect(find.text('로그인 없이 둘러보기 (체험 모드)'), findsNothing);
  });

  testWidgets('no logo; title -> subtitle -> body, title is a large header',
      (tester) async {
    await _pumpIntro(tester);

    expect(find.image(const AssetImage('assets/auth/logo.png')), findsNothing);

    final titleY = tester.getTopLeft(find.text(_title)).dy;
    final subtitleY = tester.getTopLeft(find.text(_subtitle)).dy;
    final bodyY = tester.getTopLeft(find.text(_body)).dy;
    expect(titleY, lessThan(subtitleY));
    expect(subtitleY, lessThan(bodyY));

    final titleStyle = tester.widget<Text>(find.text(_title)).style!;
    final subtitleStyle = tester.widget<Text>(find.text(_subtitle)).style!;
    final bodyStyle = tester.widget<Text>(find.text(_body)).style!;
    expect(titleStyle.fontSize, 44);
    // Capped at Bithumb Gothic's only real face (700): no synthetic bold.
    expect(titleStyle.fontWeight, FontWeight.w700);
    expect(titleStyle.fontFamily, AppTheme.bithumbGothic);
    expect(subtitleStyle.fontSize, 20);
    expect(subtitleStyle.fontWeight, FontWeight.w500);
    expect(bodyStyle.fontSize, 16);
    expect(bodyStyle.height, 1.5);

    final header = find.ancestor(
      of: find.text(_title),
      matching: find.byWidgetPredicate(
        (w) => w is Semantics && (w.properties.header ?? false),
      ),
    );
    expect(header, findsOneWidget);
  });

  testWidgets('title sits inside the illustration arc on a 390x844 phone',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await _pumpIntro(tester, onStart: () {}, mode: ObsMode.day);

    // Title starts at 30% of the full-width 3:4 intro image (~156 of 844).
    final titleTop = tester.getTopLeft(find.text(_title)).dy;
    expect(titleTop / 844, inInclusiveRange(0.15, 0.25));
    final startTop =
        tester.getTopLeft(find.byKey(IntroScreen.startButtonKey)).dy;
    // The single button sits at the bottom (32px padding).
    expect(startTop / 844, inInclusiveRange(0.85, 0.92));
    expect(tester.takeException(), isNull);
  });

  for (final mode in ObsMode.values) {
    for (final size in const [Size(360, 740), Size(430, 932)]) {
      testWidgets(
          'copy and buttons fit without overlap at '
          '${size.width.toInt()}x${size.height.toInt()} (${mode.name})',
          (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        tester.view.padding = FakeViewPadding.zero;
        tester.view.viewPadding = FakeViewPadding.zero;
        addTearDown(tester.view.reset);

        await _pumpIntro(tester, onStart: () {}, mode: mode);
        expect(tester.takeException(), isNull);

        // Title and subtitle fully on screen.
        for (final text in [_title, _subtitle]) {
          final rect = tester.getRect(find.text(text));
          expect(rect.top, greaterThanOrEqualTo(0));
          expect(rect.bottom, lessThanOrEqualTo(size.height));
        }

        final start = tester.getRect(find.byKey(IntroScreen.startButtonKey));

        // Last copy block ends above the start button.
        final body = tester.getRect(find.text(_body));
        expect(body.bottom, lessThanOrEqualTo(start.top));

        // Buttons fully on screen, stacked without overlap.
        for (final button in [start]) {
          expect(button.top, greaterThanOrEqualTo(0));
          expect(button.bottom, lessThanOrEqualTo(size.height));
        }
      });
    }
  }

  testWidgets('day and night share the same layout on a 390x844 phone',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = FakeViewPadding.zero;
    tester.view.viewPadding = FakeViewPadding.zero;
    addTearDown(tester.view.reset);

    Future<(Offset, double)> measure(ObsMode mode) async {
      // Fresh tree per mode so no state carries over between themes.
      await tester.pumpWidget(const SizedBox.shrink());
      await _pumpIntro(tester, onStart: () {}, mode: mode);
      expect(tester.takeException(), isNull);
      return (
        tester.getTopLeft(find.text(_title)),
        tester.getTopLeft(find.byKey(IntroScreen.startButtonKey)).dy,
      );
    }

    final (dayTitle, dayStartTop) = await measure(ObsMode.day);
    final (nightTitle, nightStartTop) = await measure(ObsMode.night);
    expect(nightTitle.dx, closeTo(dayTitle.dx, 0.5));
    expect(nightTitle.dy, closeTo(dayTitle.dy, 0.5));
    expect(nightStartTop, closeTo(dayStartTop, 0.5));
  });

  for (final mode in ObsMode.values) {
    testWidgets('copy colors match the mockup (${mode.name})', (tester) async {
      await _pumpIntro(tester, mode: mode);
      final night = mode == ObsMode.night;
      Color? colorOf(String text) =>
          tester.widget<Text>(find.text(text)).style?.color;
      expect(
        colorOf(_title),
        night ? const Color(0xFFFFFFFF) : const Color(0xFF1F2A44),
      );
      expect(colorOf(_subtitle), colorOf(_title));
      expect(
        colorOf(_body),
        night ? const Color(0xD9FFFFFF) : const Color(0xFF3A4560),
      );
    });

    testWidgets('single start button, no login (${mode.name})', (tester) async {
      await _pumpIntro(tester, onStart: () {}, mode: mode);

      final start = find.byKey(IntroScreen.startButtonKey);
      expect(
        find.descendant(of: start, matching: find.text(_startLabel)),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.chevron_right), findsOneWidget);
      expect(find.textContaining('카카오'), findsNothing);
      expect(find.textContaining('Google'), findsNothing);

      final screenWidth = tester.getSize(find.byType(Scaffold)).width;
      final size = tester.getSize(start);
      expect(size.height, 56);
      expect(
        size.width,
        closeTo((screenWidth - 48).clamp(0.0, IntroScreen.maxContentWidth), 0.5),
      );
      final material = tester.widget<Material>(start);
      expect(material.color, const Color(0xFFFFFFFF));
      expect(material.elevation, 0);
    });
  }

  testWidgets('day theme shows the day intro background', (tester) async {
    await _pumpIntro(tester, mode: ObsMode.day);

    expect(
      find.image(const AssetImage(IntroScreen.introDayAsset)),
      findsOneWidget,
    );
    expect(
      find.image(const AssetImage(IntroScreen.introNightAsset)),
      findsNothing,
    );
    expect(
      find.image(const AssetImage('assets/auth/starfield_bg.png')),
      findsNothing,
    );
  });

  testWidgets('night theme shows the night intro background', (tester) async {
    await _pumpIntro(tester, mode: ObsMode.night);

    expect(
      find.image(const AssetImage(IntroScreen.introNightAsset)),
      findsOneWidget,
    );
    expect(
      find.image(const AssetImage(IntroScreen.introDayAsset)),
      findsNothing,
    );
  });

  for (final mode in ObsMode.values) {
    for (final size in const [
      Size(390, 844),
      Size(360, 640),
      Size(320, 568),
      Size(1280, 720),
    ]) {
      testWidgets(
          'no overflow at ${size.width.toInt()}x${size.height.toInt()} '
          '(${mode.name})', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await _pumpIntro(tester, onStart: () {}, mode: mode);

        expect(find.text(_title), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Every button is reachable (content scrolls on short screens).
        for (final label in [_startLabel]) {
          await tester.ensureVisible(find.text(label));
          await tester.pump();
          expect(tester.takeException(), isNull);
        }
      });
    }
  }

  testWidgets('start button calls onStart', (tester) async {
    var taps = 0;
    await _pumpIntro(tester, onStart: () => taps++);

    final start = find.text(_startLabel);
    await tester.ensureVisible(start);
    await tester.pump();
    await tester.tap(start);
    await tester.pump();

    expect(taps, 1);
  });

  for (final mode in ObsMode.values) {
    testWidgets('IntroGate: start enters AppShell and is remembered (${mode.name})',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            ecologApiProvider.overrideWithValue(FakeEcologApi()),
            suitabilityApiProvider.overrideWithValue(FakeSuitabilityApi()),
            locationServiceProvider.overrideWithValue(
              FakeLocationService(
                const ObservationLocation(
                  lat: 37.5921,
                  lng: 126.3984,
                  placeName: null,
                  isFallback: true,
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.themeFor(mode),
            home: const IntroGate(),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(IntroScreen), findsOneWidget);
      expect(find.byType(AppShell), findsNothing);

      final start = find.text(_startLabel);
      await tester.ensureVisible(start);
      await tester.pump();
      await tester.tap(start);
      await tester.pumpAndSettle();

      // The permission notice comes before anything can ask for location.
      expect(find.byType(PermissionNotice), findsOneWidget);
      expect(find.text('위치 (선택)'), findsOneWidget);
      expect(find.byType(AppShell), findsNothing);
      await tester.tap(find.text('확인'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(PermissionNotice), findsNothing);
      expect(find.byType(IntroScreen), findsNothing);
      expect(find.byType(AppShell), findsOneWidget);
      expect(prefs.getBool(IntroSeenNotifier.storageKey), isTrue);
    });
  }
}
