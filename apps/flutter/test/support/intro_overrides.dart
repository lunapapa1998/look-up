import 'package:lookup/state/providers.dart';

/// Boots `MyApp` into the intro without touching SharedPreferences.
class IntroNotSeen extends IntroSeenNotifier {
  @override
  bool build() => false;
}
