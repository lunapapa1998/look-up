import 'package:flutter_test/flutter_test.dart';
import 'package:lookup/utils/moon.dart';

void main() {
  test('matches known 2026 moon phases within a few percent', () {
    expect(moonIlluminationPercent(DateTime(2026, 12, 24)), greaterThan(94));
    expect(moonIlluminationPercent(DateTime(2026, 12, 9)), lessThan(5));
    expect(moonIlluminationPercent(DateTime(2026, 12, 17)), inInclusiveRange(40, 65));
  });

  test('darkestNight finds the new moon in the coming month', () {
    final night = darkestNight(DateTime(2026, 12, 24));
    expect(night.isBefore(DateTime(2027, 1, 11)), isTrue);
    expect(night.isAfter(DateTime(2027, 1, 5)), isTrue);
    expect(moonIlluminationPercent(night), lessThan(3));
  });
}
