import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lookup/api/ecolog_api.dart';
import 'package:lookup/models/observation.dart';
import 'package:lookup/screens/observation_form_screen.dart';
import 'package:lookup/state/providers.dart';

void main() {
  testWidgets('fills species name, saves, creates observation, and pops',
      (tester) async {
    final api = FakeEcologApi();
    final navigatorKey = GlobalKey<NavigatorState>();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [ecologApiProvider.overrideWithValue(api)],
        child: MaterialApp(
          navigatorKey: navigatorKey,
          home: const Scaffold(body: SizedBox()),
        ),
      ),
    );

    navigatorKey.currentState!.push(
      MaterialPageRoute(builder: (_) => const ObservationFormScreen()),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ObservationFormScreen), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'Sparrow');
    await tester.tap(find.widgetWithText(FilledButton, '저장'));
    await tester.pumpAndSettle();

    final observations = await api.listObservations();
    expect(observations, hasLength(1));
    expect(observations.first.speciesName, 'Sparrow');
    expect(observations.first.speciesType, SpeciesType.bird);

    expect(find.byType(ObservationFormScreen), findsNothing);
  });

  testWidgets('has no photo URL or coordinate inputs', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [ecologApiProvider.overrideWithValue(FakeEcologApi())],
        child: const MaterialApp(home: ObservationFormScreen()),
      ),
    );

    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(find.text('사진 URL'), findsNothing);
    expect(find.text('위도'), findsNothing);
    expect(find.byTooltip('기록 삭제'), findsNothing);
  });

  testWidgets('an existing record can be deleted after confirming',
      (tester) async {
    final api = FakeEcologApi();
    final existing = await api.createObservation(
      ObservationCreate(speciesType: SpeciesType.bird, speciesName: '저어새'),
    );
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [ecologApiProvider.overrideWithValue(api)],
        child: MaterialApp(
          navigatorKey: navigatorKey,
          home: const Scaffold(body: SizedBox()),
        ),
      ),
    );
    navigatorKey.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => ObservationFormScreen(existing: existing),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('기록 삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(await api.listObservations(), hasLength(1));

    await tester.tap(find.byTooltip('기록 삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제'));
    await tester.pumpAndSettle();
    expect(await api.listObservations(), isEmpty);
    expect(find.byType(ObservationFormScreen), findsNothing);
  });
}
