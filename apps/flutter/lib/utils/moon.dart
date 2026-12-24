import 'dart:math' as math;

const double _synodicDays = 29.530588853;
final DateTime _newMoon = DateTime.utc(2000, 1, 6, 18, 14);

/// Approximate share of the moon that is lit at 21:00 KST on [date], 0-100.
/// Mean lunation only: within a few percent, enough to pick a dark night.
int moonIlluminationPercent(DateTime date) {
  final evening = DateTime.utc(date.year, date.month, date.day, 12);
  final age = (evening.difference(_newMoon).inMinutes / 1440) % _synodicDays;
  return ((1 - math.cos(2 * math.pi * age / _synodicDays)) / 2 * 100).round();
}

/// The darkest of the 30 nights starting at [from].
DateTime darkestNight(DateTime from) {
  final nights = [
    for (var i = 0; i < 30; i++) DateTime(from.year, from.month, from.day + i),
  ];
  return nights.reduce(
    (a, b) =>
        moonIlluminationPercent(b) < moonIlluminationPercent(a) ? b : a,
  );
}
