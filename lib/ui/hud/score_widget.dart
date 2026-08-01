import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/scoring.dart';
import '../../state/game_controller.dart';

class ScoreWidget extends ConsumerWidget {
  const ScoreWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(gameControllerProvider);
    final score = state.lastScore ??
        Scoring.compute(
          elapsed: state.elapsed,
          cardsLeftInStockAndWaste: state.cardsLeftOutAtDeterminism ?? state.game.cardsLeftInStockAndWaste,
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.stars_outlined, size: 18),
        const SizedBox(width: 4),
        Text('$score', style: Theme.of(context).textTheme.titleMedium),
      ],
    );
  }
}
