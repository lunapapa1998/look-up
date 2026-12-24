import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/trip.dart';
import '../state/discovery_providers.dart';
import '../theme/layout_tokens.dart';
import '../widgets/common/lookup_scroll_behavior.dart';
import '../widgets/common/status_view.dart';
import '../widgets/trips/trip_photo.dart';
import 'trip_detail_screen.dart';

/// '1박 2일' tab: day-birds-to-night-stars courses, one per region.
class TripsScreen extends ConsumerStatefulWidget {
  const TripsScreen({super.key});

  @override
  ConsumerState<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends ConsumerState<TripsScreen> {
  TripCategory? _category;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final trips = ref.watch(tripsProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: trips.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.page),
              child: StatusView.error(
                message: '여행 코스를 불러오지 못했어요',
                onRetry: () => ref.invalidate(tripsProvider),
              ),
            ),
          ),
          data: (all) {
            final shown = [
              for (final trip in all)
                if (_category == null || trip.category == _category) trip,
            ];
            return ListView(
              padding: const EdgeInsets.all(AppSpacing.page),
              children: [
                Text(
                  '낮에는 새, 밤에는 별.\n하룻밤 머무는 여행',
                  style: text.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  '관찰 기록과 관광공사 데이터로 만든 1박 2일 추천 코스예요.',
                  style: text.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                ScrollConfiguration(
                  behavior: const LookUpScrollBehavior(),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      spacing: AppSpacing.sm,
                      children: [
                        for (final category in [null, ...TripCategory.values])
                          ChoiceChip(
                            key: Key('trips_filter_${category?.name ?? 'all'}'),
                            label: Text(
                              category?.label ?? '전체 (${all.length})',
                            ),
                            selected: _category == category,
                            selectedColor: scheme.primary,
                            labelStyle: text.labelLarge?.copyWith(
                              color: _category == category
                                  ? scheme.onPrimary
                                  : scheme.onSurfaceVariant,
                            ),
                            padding: catalogChipPadding,
                            labelPadding: catalogChipLabelPadding,
                            onSelected: (_) =>
                                setState(() => _category = category),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                for (final trip in shown) ...[
                  _TripCard(trip: trip),
                  const SizedBox(height: AppSpacing.lg),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TripCard extends StatelessWidget {
  const _TripCard({required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      key: Key('trip_card_${trip.regionId}'),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => TripDetailScreen(trip: trip)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TripPhoto(imageUrl: trip.imageUrl, height: 160),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${trip.region} · ${trip.category.label}',
                    style: text.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    trip.title,
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  for (final stop in trip.stops)
                    if (const {'bird', 'star', 'stay'}.contains(stop.kind))
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                        child: Row(
                          children: [
                            Icon(
                              tripStopIcon(stop.kind),
                              size: 18,
                              color: scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                stop.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
