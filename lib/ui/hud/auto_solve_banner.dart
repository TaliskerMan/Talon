import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/game_controller.dart';

/// aisleriot's right-click "auto play": shown once every tableau card is
/// face up, meaning the rest of the game is fully determined.
class AutoSolveBanner extends ConsumerWidget {
  const AutoSolveBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(gameControllerProvider);
    if (!state.game.isAutoCompletable || state.game.isWon) {
      return const SizedBox.shrink();
    }
    final controller = ref.read(gameControllerProvider.notifier);
    return Material(
      color: Theme.of(context).colorScheme.primaryContainer,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_awesome, color: Theme.of(context).colorScheme.onPrimaryContainer, size: 18),
            const SizedBox(width: 8),
            Text(
              'This game is solved — finish it automatically?',
              style: TextStyle(color: Theme.of(context).colorScheme.onPrimaryContainer),
            ),
            const SizedBox(width: 12),
            FilledButton(
              onPressed: state.isAutoSolving ? null : controller.autoSolve,
              child: Text(state.isAutoSolving ? 'Solving…' : 'Auto Solve'),
            ),
          ],
        ),
      ),
    );
  }
}
