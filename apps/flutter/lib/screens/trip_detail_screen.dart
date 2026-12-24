import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/trip.dart';
import '../state/discovery_providers.dart';
import '../theme/layout_tokens.dart';
import '../utils/moon.dart';
import '../widgets/trips/trip_photo.dart';

/// A [Trip]'s timeline plus a planner: pick a date and party size, see how
/// bright the moon will be, and copy the plan to share.
class TripDetailScreen extends ConsumerStatefulWidget {
  const TripDetailScreen({super.key, required this.trip});

  final Trip trip;

  @override
  ConsumerState<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends ConsumerState<TripDetailScreen> {
  static const _maxPeople = 8;

  late final DateTime _today = ref.read(nowProvider);
  late DateTime _date = darkestNight(_today);
  int _people = 2;

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(_today.year, _today.month, _today.day),
      lastDate: DateTime(_today.year + 1, _today.month, _today.day),
      helpText: '출발일 선택',
    );
    if (picked != null) setState(() => _date = picked);
  }

  static String _day(DateTime d) =>
      '${d.month}월 ${d.day}일(${'월화수목금토일'[d.weekday - 1]})';

  static String _moonAdvice(int percent) => switch (percent) {
    <= 30 => '달이 어두워 별 보기 좋은 밤이에요',
    <= 70 => '달빛이 조금 있어요. 밝은 별자리를 찾아보세요',
    _ => '달이 밝아 별이 덜 보여요. 달 구경하기 좋은 밤이에요',
  };

  String _planText() {
    final next = _date.add(const Duration(days: 1));
    final lines = [
      '[위를봐요] ${widget.trip.title}',
      '${_day(_date)} ~ ${_day(next)} · $_people명',
      for (final day in [1, 2]) ...[
        '',
        '$day일차',
        for (final stop in widget.trip.stops)
          if (stop.day == day) '${stop.time} ${stop.title}',
      ],
    ];
    return lines.join('\n');
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _planText()));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('일정을 복사했어요. 원하는 대화방에 붙여넣으세요')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final trip = widget.trip;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final moon = moonIlluminationPercent(_date);

    return Scaffold(
      appBar: AppBar(title: Text(trip.region)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
        children: [
          TripPhoto(imageUrl: trip.imageUrl, height: 200),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.page),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  trip.title,
                  style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                for (final day in [1, 2]) ...[
                  const SizedBox(height: AppSpacing.xl),
                  Text('$day일차', style: text.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  for (final stop in trip.stops)
                    if (stop.day == day) _StopRow(stop: stop),
                ],
                const SizedBox(height: AppSpacing.xl),
                Text('여행 계획 미리보기', style: text.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        OutlinedButton.icon(
                          key: const Key('trip_plan_date'),
                          onPressed: _pickDate,
                          icon: const Icon(Icons.calendar_today, size: 18),
                          label: Text('출발 ${_day(_date)}'),
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: Text('인원', style: text.bodyMedium),
                            ),
                            IconButton(
                              tooltip: '인원 줄이기',
                              onPressed: _people > 1
                                  ? () => setState(() => _people--)
                                  : null,
                              icon: const Icon(Icons.remove),
                            ),
                            Text('$_people명', style: text.titleSmall),
                            IconButton(
                              tooltip: '인원 늘리기',
                              onPressed: _people < _maxPeople
                                  ? () => setState(() => _people++)
                                  : null,
                              icon: const Icon(Icons.add),
                            ),
                          ],
                        ),
                        Text(
                          '달 밝기 약 $moon% · ${_moonAdvice(moon)}',
                          key: const Key('trip_plan_moon'),
                          style: text.bodyMedium,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        FilledButton.icon(
                          key: const Key('trip_plan_copy'),
                          onPressed: _copy,
                          icon: const Icon(Icons.copy, size: 18),
                          label: const Text('일정 복사하기'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  '공공데이터로 만든 추천 일정이에요. 예약과 결제는 지원하지 않으니, '
                  '영업시간과 숙소 예약은 방문 전에 직접 확인해 주세요.',
                  style: text.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StopRow extends StatelessWidget {
  const _StopRow({required this.stop});

  final TripStop stop;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 48,
            child: Text(
              stop.time,
              style: text.labelLarge?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
          Icon(tripStopIcon(stop.kind), size: 20),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stop.title,
                  style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (stop.description.isNotEmpty)
                  Text(
                    stop.description,
                    style: text.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
