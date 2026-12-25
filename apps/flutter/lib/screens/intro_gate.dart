import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/providers.dart';
import 'app_shell.dart';
import 'intro_screen.dart';

/// Shows [IntroScreen] on the first launch only, then the main [AppShell].
class IntroGate extends ConsumerWidget {
  const IntroGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(introSeenProvider)) return const AppShell();
    return IntroScreen(
      onStart: () async {
        await showDialog<void>(
          context: context,
          builder: (_) => const PermissionNotice(),
        );
        if (context.mounted) ref.read(introSeenProvider.notifier).markSeen();
      },
    );
  }
}

/// Tells the user which permission the app may ask for, and why, before the
/// system ever asks. Korean app-permission rules expect this notice.
class PermissionNotice extends StatelessWidget {
  const PermissionNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AlertDialog(
      scrollable: true,
      title: const Text('앱 접근 권한 안내'),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('위치 (선택)', style: text.titleSmall),
          const SizedBox(height: 4),
          const Text(
            '내 위치에서 가장 가까운 관찰 지역을 찾을 때만 사용해요. '
            '위치는 저장하거나 서버로 보내지 않아요.',
          ),
          const SizedBox(height: 16),
          const Text('허용하지 않아도 지역을 직접 골라 모든 기능을 쓸 수 있어요. 필수 권한은 없어요.'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('확인'),
        ),
      ],
    );
  }
}
