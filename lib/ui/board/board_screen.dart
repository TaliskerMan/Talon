import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/move.dart';
import '../../state/game_controller.dart';
import '../../state/settings_controller.dart';
import '../dialogs/new_game_dialog.dart';
import '../dialogs/win_dialog.dart';
import '../hud/auto_solve_banner.dart';
import '../hud/score_widget.dart';
import '../hud/timer_widget.dart';
import 'pile_widget.dart';
import 'positioned_card.dart';

import '../dialogs/about_dialog.dart';

class BoardScreen extends ConsumerStatefulWidget {
  const BoardScreen({super.key});

  @override
  ConsumerState<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends ConsumerState<BoardScreen> {
  @override
  Widget build(BuildContext context) {
    ref.listen(gameControllerProvider.select((s) => s.game.isWon), (previous, isWon) {
      if (isWon && previous != true) {
        WidgetsBinding.instance.addPostFrameCallback((_) => showWinDialog(context, ref));
      }
    });

    final controller = ref.read(gameControllerProvider.notifier);
    final game = ref.watch(gameControllerProvider.select((s) => s.game));
    final soundEnabled = ref.watch(settingsControllerProvider.select((s) => s.soundEnabled));

    bool canAccept(PileRef from, PileRef to, int count) => game.canMove(from, to, count: count);
    void drop(PileRef from, PileRef to, int count) => controller.tryMove(from, to, count: count);
    void doubleTap(PileRef from) => controller.doubleClick(from);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Talon'),
        actions: [
          IconButton(
            tooltip: soundEnabled ? 'Mute sound' : 'Unmute sound',
            icon: Icon(soundEnabled ? Icons.volume_up : Icons.volume_off),
            onPressed: () => ref
                .read(settingsControllerProvider.notifier)
                .setSoundEnabled(!soundEnabled),
          ),
          IconButton(
            tooltip: 'Undo',
            icon: const Icon(Icons.undo),
            onPressed: controller.undo,
          ),
          IconButton(
            tooltip: 'New game',
            icon: const Icon(Icons.refresh),
            onPressed: () => showNewGameDialog(context, ref),
          ),
          IconButton(
            tooltip: 'About & License',
            icon: const Icon(Icons.info_outline),
            onPressed: () => showTalonAboutDialog(context),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: const [TimerWidget(), ScoreWidget()],
              ),
              const SizedBox(height: 8),
              const AutoSolveBanner(),
              const SizedBox(height: 8),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    const columns = 7;
                    const spacing = 10.0;
                    final cardWidth =
                        (constraints.maxWidth - spacing * (columns - 1)) / columns;
                    final cardHeight = cardWidth / kCardAspectRatio;

                    return SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              StockPileView(
                                pile: game.stock,
                                canRedeal: game.canRedeal,
                                width: cardWidth,
                                height: cardHeight,
                                onTap: controller.dealFromStock,
                              ),
                              SizedBox(width: spacing),
                              WastePileView(
                                pile: game.waste,
                                pileRef: PileRef.waste,
                                width: cardWidth,
                                height: cardHeight,
                                onDoubleTap: doubleTap,
                              ),
                              const Spacer(),
                              for (var i = 0; i < 4; i++) ...[
                                if (i > 0) SizedBox(width: spacing),
                                FoundationPileView(
                                  pile: game.foundations[i],
                                  pileRef: PileRef.foundation(i),
                                  width: cardWidth,
                                  height: cardHeight,
                                  canAccept: canAccept,
                                  onDrop: drop,
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 18),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (var i = 0; i < 7; i++) ...[
                                if (i > 0) SizedBox(width: spacing),
                                TableauPileView(
                                  pile: game.tableaus[i],
                                  pileRef: PileRef.tableau(i),
                                  width: cardWidth,
                                  cardHeight: cardHeight,
                                  canAccept: canAccept,
                                  onDrop: drop,
                                  onDoubleTap: doubleTap,
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
