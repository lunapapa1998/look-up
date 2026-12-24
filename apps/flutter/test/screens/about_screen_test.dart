import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lookup/screens/about_screen.dart';

void main() {
  testWidgets('credits every provider and opens the privacy policy', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));
    for (final name in ['한국관광공사', '기상청', 'GBIF.org', 'OpenStreetMap']) {
      expect(find.textContaining(name), findsOneWidget);
    }

    await tester.tap(find.text('개인정보처리방침'));
    await tester.pumpAndSettle();
    expect(find.textContaining('휴대폰에만 저장됩니다'), findsOneWidget);
    expect(find.textContaining('**'), findsNothing);
  });
}
