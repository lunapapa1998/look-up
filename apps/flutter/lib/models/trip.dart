enum TripCategory {
  coast('바닷가·갯벌'),
  inland('산·들');

  const TripCategory(this.label);
  final String label;
}

/// One place on a [Trip], in visiting order.
class TripStop {
  const TripStop({
    required this.day,
    required this.time,
    required this.kind,
    required this.title,
    required this.description,
    required this.lat,
    required this.lng,
    this.imageUrl,
  });

  final int day;

  /// Suggested start, 'HH:mm'.
  final String time;

  /// bird | food | star | stay | trail | attraction
  final String kind;
  final String title;
  final String description;
  final double lat;
  final double lng;
  final String? imageUrl;

  factory TripStop.fromJson(Map<String, dynamic> json) => TripStop(
    day: json['day'] as int,
    time: json['time'] as String,
    kind: json['kind'] as String,
    title: json['title'] as String,
    description: json['description'] as String,
    lat: (json['lat'] as num).toDouble(),
    lng: (json['lng'] as num).toDouble(),
    imageUrl: json['imageUrl'] as String?,
  );
}

/// A 1박 2일 course assembled from public data (backend `app/trips.py`).
/// Nothing here is a product: there is no price and no reservation.
class Trip {
  const Trip({
    required this.regionId,
    required this.region,
    required this.category,
    required this.title,
    required this.stops,
    this.imageUrl,
  });

  final String regionId;
  final String region;
  final TripCategory category;
  final String title;
  final List<TripStop> stops;
  final String? imageUrl;

  factory Trip.fromJson(Map<String, dynamic> json) => Trip(
    regionId: json['regionId'] as String,
    region: json['region'] as String,
    category: TripCategory.values.byName(json['category'] as String),
    title: json['title'] as String,
    imageUrl: json['imageUrl'] as String?,
    stops: [
      for (final stop in json['stops'] as List<dynamic>)
        TripStop.fromJson(stop as Map<String, dynamic>),
    ],
  );
}
