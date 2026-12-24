import 'package:flutter/material.dart';

import '../models/trails.dart';
import 'heritage_eats_list.dart';

/// Attractions, food and stays from TourAPI, each group hidden when it has
/// no places.
class NearbyPlacesSection extends StatelessWidget {
  const NearbyPlacesSection({
    super.key,
    required this.attractions,
    required this.food,
    required this.stays,
  });

  /// Places near the end of [course].
  NearbyPlacesSection.ofCourse(TrailCourse course, {Key? key})
    : this(
        key: key,
        attractions: course.attractions,
        food: course.heritageEats,
        stays: course.stays,
      );

  final List<HeritageEat> attractions;
  final List<HeritageEat> food;
  final List<HeritageEat> stays;

  @override
  Widget build(BuildContext context) {
    final titleStyle = Theme.of(context).textTheme.titleSmall;
    final groups = [
      ('주변 볼거리', Icons.photo_camera_outlined, attractions),
      ('주변 음식점', Icons.storefront, food),
      ('하룻밤 묵을 곳', Icons.hotel_outlined, stays),
    ].where((group) => group.$3.isNotEmpty).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (title, icon, places) in groups) ...[
          Text(title, style: titleStyle),
          const SizedBox(height: 8),
          HeritageEatsList(eats: places, icon: icon),
          const SizedBox(height: 24),
        ],
      ],
    );
  }
}
