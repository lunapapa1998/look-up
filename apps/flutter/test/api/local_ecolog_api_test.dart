import 'package:flutter_test/flutter_test.dart';
import 'package:lookup/api/ecolog_api.dart';
import 'package:lookup/models/observation.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('records survive an app restart, newest first, with unique ids', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final first = LocalEcologApi(prefs);
    await first.createObservation(
      ObservationCreate(
        speciesType: SpeciesType.bird,
        speciesName: '저어새',
        observedAt: DateTime.utc(2026, 12, 1),
      ),
    );
    final star = await first.createObservation(
      ObservationCreate(
        speciesType: SpeciesType.star,
        speciesName: '오리온자리',
        observedAt: DateTime.utc(2026, 12, 2),
      ),
    );

    final restarted = LocalEcologApi(prefs);
    expect(
      (await restarted.listObservations()).map((o) => o.speciesName),
      ['오리온자리', '저어새'],
    );
    await restarted.deleteObservation(star.id);
    await restarted.createObservation(
      ObservationCreate(speciesType: SpeciesType.bird, speciesName: '황로'),
    );

    final again = await LocalEcologApi(prefs).listObservations();
    expect(again.map((o) => o.speciesName), ['황로', '저어새']);
    expect(again.map((o) => o.id).toSet(), hasLength(2));
  });
}
