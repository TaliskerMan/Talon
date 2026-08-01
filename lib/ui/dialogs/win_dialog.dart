import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/game_controller.dart';
import '../../state/stats_repository.dart';
import '../hud/timer_widget.dart';
import 'new_game_dialog.dart';

Future<void> showWinDialog(BuildContext context, WidgetRef ref) {
  final state = ref.read(gameControllerProvider);
  final drawMode = state.game.drawMode;
  final stats = ref.read(statsRepositoryProvider);

  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      title: const Text('You won!'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Time: ${formatElapsed(state.elapsed)}'),
          const SizedBox(height: 4),
          Text('Score: ${state.lastScore ?? 0}'),
          const Divider(height: 24),
          FutureBuilder<(GameResult?, GameResult?, double)>(
            future: () async {
              final bestScore = await stats.bestScore(drawMode);
              final bestTime = await stats.bestTime(drawMode);
              final winRate = await stats.winRate(drawMode);
              return (bestScore, bestTime, winRate);
            }(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                );
              }
              final (bestScore, bestTime, winRate) = snapshot.data!;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Best score: ${bestScore?.score ?? state.lastScore ?? 0}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Text(
                    'Best time: ${bestTime != null ? formatElapsed(Duration(seconds: bestTime.elapsedSeconds)) : formatElapsed(state.elapsed)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Text(
                    'Win rate (${drawMode.name}): ${(winRate * 100).toStringAsFixed(0)}%',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              );
            },
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close')),
        FilledButton(
          onPressed: () {
            Navigator.of(context).pop();
            showNewGameDialog(context, ref);
          },
          child: const Text('New game'),
        ),
      ],
    ),
  );
}
