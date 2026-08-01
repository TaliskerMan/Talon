import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/klondike_game.dart';
import '../../state/game_controller.dart';
import '../../state/settings_controller.dart';

Future<void> showNewGameDialog(BuildContext context, WidgetRef ref) {
  var selected = ref.read(settingsControllerProvider).drawMode;
  return showDialog<void>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('New game'),
        content: RadioGroup<DrawMode>(
          groupValue: selected,
          onChanged: (v) => setState(() => selected = v!),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              RadioListTile<DrawMode>(
                title: Text('Draw 1 card'),
                subtitle: Text('2 redeals'),
                value: DrawMode.one,
              ),
              RadioListTile<DrawMode>(
                title: Text('Draw 3 cards'),
                subtitle: Text('Unlimited redeals'),
                value: DrawMode.three,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              ref.read(settingsControllerProvider.notifier).setDrawMode(selected);
              ref.read(gameControllerProvider.notifier).newGame(selected);
              Navigator.of(context).pop();
            },
            child: const Text('Start'),
          ),
        ],
      ),
    ),
  );
}
