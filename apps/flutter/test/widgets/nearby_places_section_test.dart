import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lookup/models/trails.dart';
import 'package:lookup/widgets/nearby_places_section.dart';

Map<String, dynamic> _place(String name) => {
  'name': name,
  'addr': '인천 강화군',
  'distanceM': 800,
  'lat': 37.6,
  'lng': 126.4,
  'contentId': name,
};

TrailCourse _course({List<Object>? attractions, List<Object>? stays}) =>
    TrailCourse.fromJson({
      'crsIdx': 'c1',
      'name': '강화나들길',
      'sigun': '인천 강화군',
      'distanceKm': 10,
      'durationMin': 180,
      'level': 1,
      'cycle': '비순환형',
      'gpxUrl': '',
      'start': {'lat': 37.6, 'lng': 126.4},
      'end': {'lat': 37.6, 'lng': 126.4},
      'nightSky': {
        'sqmValue': 20.1,
        'bortleClass': 4,
        'skyClass': '교외',
        'status': 'approx',
      },
      'heritageEats': [_place('밥집')],
      'attractions': ?attractions,
      'stays': ?stays,
    });

Future<void> _pump(WidgetTester tester, TrailCourse course) =>
    tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: NearbyPlacesSection.ofCourse(course),
          ),
        ),
      ),
    );

void main() {
  testWidgets('groups attractions, food and stays', (tester) async {
    await _pump(
      tester,
      _course(attractions: [_place('고려궁지')], stays: [_place('한옥')]),
    );
    for (final text in ['주변 볼거리', '고려궁지', '주변 음식점', '밥집', '하룻밤 묵을 곳', '한옥']) {
      expect(find.text(text), findsOneWidget);
    }
  });

  testWidgets('data without the new fields hides those groups', (tester) async {
    await _pump(tester, _course());
    expect(find.text('밥집'), findsOneWidget);
    expect(find.text('주변 볼거리'), findsNothing);
    expect(find.text('하룻밤 묵을 곳'), findsNothing);
  });
}
