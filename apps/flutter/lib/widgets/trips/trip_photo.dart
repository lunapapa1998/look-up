import 'package:flutter/material.dart';

IconData tripStopIcon(String kind) => switch (kind) {
  'bird' => Icons.visibility_outlined,
  'food' => Icons.storefront,
  'star' => Icons.nights_stay_outlined,
  'stay' => Icons.hotel_outlined,
  'trail' => Icons.hiking,
  _ => Icons.photo_camera_outlined,
};

/// TourAPI photo with its credit, or the app's night-sky art when a trip has
/// no freely usable photo (or it cannot be loaded).
class TripPhoto extends StatelessWidget {
  const TripPhoto({super.key, required this.imageUrl, required this.height});

  final String? imageUrl;
  final double height;

  @override
  Widget build(BuildContext context) {
    final fallback = Image.asset(
      'assets/brand/intro_night.png',
      width: double.infinity,
      height: height,
      fit: BoxFit.cover,
      alignment: Alignment.topCenter,
      excludeFromSemantics: true,
    );
    final url = imageUrl;
    if (url == null) return fallback;
    return Image.network(
      url,
      width: double.infinity,
      height: height,
      fit: BoxFit.cover,
      excludeFromSemantics: true,
      // Web only: the photo server sends no CORS header.
      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
      errorBuilder: (_, _, _) => fallback,
      frameBuilder: (context, child, frame, _) => frame == null
          ? SizedBox(width: double.infinity, height: height)
          : Stack(
              children: [
                child,
                Positioned(
                  right: 8,
                  bottom: 6,
                  child: Text(
                    '사진: 한국관광공사',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Colors.white,
                      shadows: const [Shadow(blurRadius: 4)],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
