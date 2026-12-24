import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lookup/api/trips_api.dart';
import 'package:lookup/models/discovery.dart';
import 'package:lookup/models/trip.dart';
import 'package:lookup/screens/trips_screen.dart';
import 'package:lookup/state/discovery_providers.dart';
import 'package:lookup/theme/app_theme.dart';

Map<String, dynamic> _stop(int day, String time, String kind, String title) => {
  'day': day,
  'time': time,
  'kind': kind,
  'title': title,
  'description': '$title 설명',
  'lat': 34.9,
  'lng': 127.5,
  'imageUrl': null,
};

final _trips = [
  Trip.fromJson({
    'regionId': 'suncheon',
    'region': '전남 순천시',
    'category': 'coast',
    'title': '순천 흑두루미와 별밤',
    'imageUrl': null,
    'stops': [
      _stop(1, '14:00', 'bird', '순천만 갯벌'),
      _stop(1, '18:00', 'food', '밥집'),
      _stop(1, '20:30', 'star', '와온해변'),
      _stop(1, '22:00', 'stay', '한옥'),
      _stop(2, '09:00', 'trail', '남파랑길 61코스'),
    ],
  }),
  Trip.fromJson({
    'regionId': 'muju',
    'region': '전북 무주군',
    'category': 'inland',
    'title': '무주 물닭과 별밤',
    'imageUrl': null,
    'stops': [_stop(1, '14:00', 'bird', '남대천')],
  }),
];

class _Api implements TripsApi {
  _Api({this.fail = false});
  bool fail;

  @override
  Future<List<Trip>> fetchTrips() async =>
      fail ? throw Exception('offline') : _trips;
}

Future<void> _pump(WidgetTester tester, _Api api, {Size? size, ObsMode? mode}) async {
  tester.view.physicalSize = size ?? const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        tripsApiProvider.overrideWithValue(api),
        nowProvider.overrideWithValue(DateTime(2026, 12, 24, 10)),
      ],
      child: MaterialApp(
        theme: AppTheme.themeFor(mode ?? ObsMode.day),
        home: const TripsScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('filters trips by category and never shows a price', (
    tester,
  ) async {
    await _pump(tester, _Api());
    expect(find.text('전체 (2)'), findsOneWidget);
    expect(find.byKey(const Key('trip_card_muju')), findsOneWidget);

    await tester.tap(find.byKey(const Key('trips_filter_coast')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('trip_card_suncheon')), findsOneWidget);
    expect(find.byKey(const Key('trip_card_muju')), findsNothing);
    expect(find.textContaining(RegExp(r'\d원')), findsNothing);
  });

  testWidgets('detail plans a dark night and copies the plan', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await _pump(tester, _Api());
    await tester.tap(find.byKey(const Key('trip_card_suncheon')));
    await tester.pumpAndSettle();

    expect(find.text('1일차'), findsOneWidget);
    expect(find.text('남파랑길 61코스'), findsOneWidget);
    // Defaults to the darkest night of the coming month.
    expect(find.textContaining('별 보기 좋은 밤이에요'), findsOneWidget);
    expect(find.textContaining('예약과 결제는 지원하지 않으니'), findsOneWidget);

    await tester.tap(find.byTooltip('인원 늘리기'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('trip_plan_copy')));
    await tester.pump();
    expect(copied, contains('순천 흑두루미와 별밤'));
    expect(copied, contains('· 3명'));
    expect(copied, contains('20:30 와온해변'));
  });

  testWidgets('a failed load can be retried', (tester) async {
    final api = _Api(fail: true);
    await _pump(tester, api);
    expect(find.text('여행 코스를 불러오지 못했어요'), findsOneWidget);

    api.fail = false;
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('trip_card_suncheon')), findsOneWidget);
  });

  for (final mode in ObsMode.values) {
    testWidgets('no overflow at 320x568 (${mode.name})', (tester) async {
      await _pump(tester, _Api(), size: const Size(320, 568), mode: mode);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byKey(const Key('trip_card_suncheon')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('순천 흑두루미와 별밤'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).last, const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
