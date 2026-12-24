import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/observation.dart';

/// Thrown by [EcologApi] implementations, e.g. 404 for an unknown record id.
class EcologApiException implements Exception {
  final int statusCode;
  final String message;

  EcologApiException(this.statusCode, this.message);

  @override
  String toString() => 'EcologApiException($statusCode): $message';
}

/// Storage contract for observation records and badge progress.
abstract class EcologApi {
  Future<List<Observation>> listObservations({SpeciesType? speciesType});

  Future<Observation> getObservation(int id);

  Future<Observation> createObservation(ObservationCreate body);

  Future<Observation> updateObservation(int id, ObservationUpdate body);

  Future<void> deleteObservation(int id);

  Future<List<BadgeProgress>> listBadges();
}

/// In-memory [EcologApi]: used directly by tests, and as the base of
/// [LocalEcologApi].
class FakeEcologApi implements EcologApi {
  final List<Observation> _observations = [];
  int _nextId;

  static final List<Badge> _badgeCatalog = [
    Badge(
      id: 'first_step',
      name: '첫 관찰',
      description: '첫 관찰 기록을 남겼어요',
      targetCount: 1,
    ),
    Badge(
      id: 'explorer',
      name: '탐험가',
      description: '총 5개의 관찰을 기록했어요',
      targetCount: 5,
    ),
    Badge(
      id: 'master',
      name: '관찰 마스터',
      description: '총 20개의 관찰을 기록했어요',
      targetCount: 20,
    ),
    Badge(
      id: 'bird_watcher',
      name: '새 관찰자',
      description: '새(bird) 관찰을 5회 기록했어요',
      targetCount: 5,
    ),
    Badge(
      id: 'star_gazer',
      name: '별 관찰자',
      description: '별(star) 관찰을 5회 기록했어요',
      targetCount: 5,
    ),
  ];

  FakeEcologApi({List<Observation>? seed}) : _nextId = 1 {
    if (seed != null) {
      _observations.addAll(seed);
      for (final o in seed) {
        if (o.id >= _nextId) _nextId = o.id + 1;
      }
    }
  }

  @override
  Future<List<Observation>> listObservations({SpeciesType? speciesType}) async {
    if (speciesType == null) return List.of(_observations);
    return _observations.where((o) => o.speciesType == speciesType).toList();
  }

  @override
  Future<Observation> getObservation(int id) async {
    for (final o in _observations) {
      if (o.id == id) return o;
    }
    throw EcologApiException(404, 'Observation $id not found');
  }

  @override
  Future<Observation> createObservation(ObservationCreate body) async {
    final now = DateTime.now().toUtc();
    final observation = Observation(
      id: _nextId++,
      speciesType: body.speciesType,
      speciesName: body.speciesName,
      note: body.note,
      photoUrl: body.photoUrl,
      observedAt: body.observedAt ?? now,
      lat: body.lat,
      lng: body.lng,
      createdAt: now,
    );
    _observations.add(observation);
    return observation;
  }

  @override
  Future<Observation> updateObservation(int id, ObservationUpdate body) async {
    final index = _observations.indexWhere((o) => o.id == id);
    if (index == -1) throw EcologApiException(404, 'Observation $id not found');
    final merged = {..._observations[index].toJson(), ...body.toJson()};
    final updated = Observation.fromJson(merged);
    _observations[index] = updated;
    return updated;
  }

  @override
  Future<void> deleteObservation(int id) async {
    final index = _observations.indexWhere((o) => o.id == id);
    if (index == -1) throw EcologApiException(404, 'Observation $id not found');
    _observations.removeAt(index);
  }

  @override
  Future<List<BadgeProgress>> listBadges() async {
    return _badgeCatalog.map((badge) {
      final int count;
      switch (badge.id) {
        case 'bird_watcher':
          count = _observations
              .where((o) => o.speciesType == SpeciesType.bird)
              .length;
          break;
        case 'star_gazer':
          count = _observations
              .where((o) => o.speciesType == SpeciesType.star)
              .length;
          break;
        default:
          count = _observations.length;
      }
      return BadgeProgress(
        badge: badge,
        achieved: count >= badge.targetCount,
        currentCount: count,
      );
    }).toList();
  }
}

/// On-device [EcologApi]: records live in [SharedPreferences] as JSON and are
/// never sent to a server. Uninstalling the app removes them.
class LocalEcologApi extends FakeEcologApi {
  LocalEcologApi(this._prefs) : super(seed: _load(_prefs));

  static const storageKey = 'ecolog.observations.v1';

  final SharedPreferences _prefs;

  static List<Observation> _load(SharedPreferences prefs) {
    final raw = prefs.getString(storageKey);
    if (raw == null) return const [];
    return (json.decode(raw) as List<dynamic>)
        .map((e) => Observation.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> _persist() async {
    final all = await super.listObservations();
    await _prefs.setString(
      storageKey,
      json.encode([for (final o in all) o.toJson()]),
    );
  }

  /// Newest observation first.
  @override
  Future<List<Observation>> listObservations({SpeciesType? speciesType}) async {
    final all = await super.listObservations(speciesType: speciesType);
    return all..sort((a, b) => b.observedAt.compareTo(a.observedAt));
  }

  @override
  Future<Observation> createObservation(ObservationCreate body) async {
    final created = await super.createObservation(body);
    await _persist();
    return created;
  }

  @override
  Future<Observation> updateObservation(int id, ObservationUpdate body) async {
    final updated = await super.updateObservation(id, body);
    await _persist();
    return updated;
  }

  @override
  Future<void> deleteObservation(int id) async {
    await super.deleteObservation(id);
    await _persist();
  }
}
