import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/ecolog_api.dart';
import '../models/observation.dart';
import '../state/providers.dart';

/// Create/edit form for a single [Observation].
///
/// Create mode when [existing] is null, edit mode (pre-filled) otherwise.
///
/// [initialSpeciesType]/[initialSpeciesName] optionally prefill a NEW record
/// (spec 058 Phase 1); they are ignored in edit mode, where [existing] wins.
class ObservationFormScreen extends ConsumerStatefulWidget {
  final Observation? existing;
  final SpeciesType? initialSpeciesType;
  final String? initialSpeciesName;

  const ObservationFormScreen({
    super.key,
    this.existing,
    this.initialSpeciesType,
    this.initialSpeciesName,
  });

  @override
  ConsumerState<ObservationFormScreen> createState() =>
      _ObservationFormScreenState();
}

class _ObservationFormScreenState extends ConsumerState<ObservationFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late SpeciesType _speciesType;
  late final TextEditingController _speciesNameController;
  late final TextEditingController _noteController;
  bool _saving = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _speciesType = existing != null
        ? existing.speciesType
        : widget.initialSpeciesType ?? SpeciesType.bird;
    _speciesNameController = TextEditingController(
      text: existing != null
          ? existing.speciesName
          : widget.initialSpeciesName ?? '',
    );
    _noteController = TextEditingController(text: existing?.note ?? '');
  }

  @override
  void dispose() {
    _speciesNameController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    final speciesName = _speciesNameController.text.trim();
    final note = _noteController.text.trim();

    try {
      final notifier = ref.read(observationsProvider.notifier);
      if (_isEditing) {
        await notifier.updateObservation(
          widget.existing!.id,
          ObservationUpdate(
            speciesType: _speciesType,
            speciesName: speciesName,
            note: note.isEmpty ? null : note,
            noteSet: true,
          ),
        );
      } else {
        await notifier.createObservation(
          ObservationCreate(
            speciesType: _speciesType,
            speciesName: speciesName,
            note: note.isEmpty ? null : note,
          ),
        );
      }
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      final navigator = Navigator.of(context);
      if (!_isEditing) {
        messenger.showSnackBar(const SnackBar(content: Text('기록했어요')));
      }
      navigator.pop();
    } on EcologApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('이 기록을 삭제할까요?'),
        content: const Text('삭제한 기록은 되돌릴 수 없어요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final navigator = Navigator.of(context);
    await ref
        .read(observationsProvider.notifier)
        .deleteObservation(widget.existing!.id);
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? '관찰 수정' : '새 관찰 기록'),
        actions: [
          if (_isEditing)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: '기록 삭제',
              onPressed: _saving ? null : _delete,
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<SpeciesType>(
              segments: const [
                ButtonSegment(
                  value: SpeciesType.bird,
                  label: Text('새'),
                  icon: Icon(Icons.flutter_dash),
                ),
                ButtonSegment(
                  value: SpeciesType.star,
                  label: Text('별'),
                  icon: Icon(Icons.star),
                ),
              ],
              selected: {_speciesType},
              onSelectionChanged: (selection) {
                setState(() => _speciesType = selection.first);
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _speciesNameController,
              decoration: const InputDecoration(labelText: '무엇을 봤나요?', hintText: '예: 저어새, 오리온자리'),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return '이름을 입력해주세요';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _noteController,
              decoration: const InputDecoration(labelText: '메모'),
              maxLines: 3,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? '저장 중...' : '저장'),
            ),
          ],
        ),
      ),
    );
  }
}
