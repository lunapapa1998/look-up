import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/location_service.dart';
import '../state/discovery_providers.dart';
import '../theme/layout_tokens.dart';

/// Lets the user switch the whole app to another supported region.
Future<void> showRegionPicker(BuildContext context) => showModalBottomSheet(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  constraints: BoxConstraints(
    maxHeight: MediaQuery.sizeOf(context).height * 0.75,
  ),
  builder: (_) => const _RegionPicker(),
);

class _RegionPicker extends ConsumerWidget {
  const _RegionPicker();

  Future<void> _useDevice(BuildContext context, WidgetRef ref) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    var message = '현재 위치를 가져오지 못했어요';
    try {
      await ref.read(locationProvider.notifier).moveToDevice();
      message = '가장 가까운 지역 정보를 보여드려요';
    } on LocationUnavailableException catch (e) {
      message = e.message;
    } catch (_) {
      // Keep the generic message.
    }
    navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final regions = ref.watch(regionsProvider);
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
          child: Text('어디를 볼까요?', style: text.titleMedium),
        ),
        const SizedBox(height: AppSpacing.sm),
        ListTile(
          leading: const Icon(Icons.my_location),
          title: const Text('내 위치에서 가까운 지역'),
          onTap: () => _useDevice(context, ref),
        ),
        ...regions.when(
          loading: () => const [
            Padding(
              padding: EdgeInsets.all(AppSpacing.xl),
              child: Center(child: CircularProgressIndicator()),
            ),
          ],
          error: (_, _) => [
            ListTile(
              leading: const Icon(Icons.refresh),
              title: const Text('지역 목록을 불러오지 못했어요. 다시 시도'),
              onTap: () => ref.invalidate(regionsProvider),
            ),
          ],
          data: (response) => [
            for (final region in response.regions)
              ListTile(
                key: Key('region_option_${region.id}'),
                leading: const Icon(Icons.place_outlined),
                title: Text(region.label),
                onTap: () {
                  ref.read(locationProvider.notifier).moveToRegion(region);
                  Navigator.of(context).pop();
                },
              ),
          ],
        ),
      ],
    );
  }
}
