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
      onStart: () => ref.read(introSeenProvider.notifier).markSeen(),
    );
  }
}
