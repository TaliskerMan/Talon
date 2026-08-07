import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/move.dart';
import '../../services/gnome_theme_service.dart';
import '../../state/game_controller.dart';
import '../../state/settings_controller.dart';
import '../dialogs/about_dialog.dart';
import '../dialogs/new_game_dialog.dart';
import '../dialogs/win_dialog.dart';
import '../hud/auto_solve_banner.dart';
import '../hud/score_widget.dart';
import '../hud/timer_widget.dart';
import 'pile_widget.dart';
import 'positioned_card.dart';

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
    final cardScale = ref.watch(settingsControllerProvider.select((s) => s.cardScale));
    final cardTheme = ref.watch(settingsControllerProvider.select((s) => s.cardTheme));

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
            tooltip: 'Zoom Out (Smaller cards)',
            icon: const Icon(Icons.zoom_out),
            onPressed: cardScale > 0.25
                ? () => ref
                    .read(settingsControllerProvider.notifier)
                    .setCardScale(cardScale - 0.1)
                : null,
          ),
          IconButton(
            tooltip: 'Zoom In (Larger cards)',
            icon: const Icon(Icons.zoom_in),
            onPressed: cardScale < 1.5
                ? () => ref
                    .read(settingsControllerProvider.notifier)
                    .setCardScale(cardScale + 0.1)
                : null,
          ),
          PopupMenuButton<double>(
            tooltip: 'Card size',
            icon: const Icon(Icons.aspect_ratio),
            onSelected: (scale) =>
                ref.read(settingsControllerProvider.notifier).setCardScale(scale),
            itemBuilder: (context) => const [
              PopupMenuItem(value: 0.25, child: Text('25% (Tiny - Laptop)')),
              PopupMenuItem(value: 0.35, child: Text('35% (Compact)')),
              PopupMenuItem(value: 0.50, child: Text('50% (Small)')),
              PopupMenuItem(value: 0.75, child: Text('75% (Medium)')),
              PopupMenuItem(value: 1.00, child: Text('100% (Normal)')),
              PopupMenuItem(value: 1.25, child: Text('125% (Large)')),
              PopupMenuItem(value: 1.50, child: Text('150% (Extra Large)')),
            ],
          ),
          PopupMenuButton<String>(
            tooltip: 'Card deck theme',
            icon: const Icon(Icons.style),
            onSelected: (themeKey) async {
              await ref.read(settingsControllerProvider.notifier).setCardTheme(themeKey);
            },
            itemBuilder: (context) {
              final availableGnomeThemes = GnomeThemeService.getAvailableThemes();
              return [
                PopupMenuItem<String>(
                  value: 'default',
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        cardTheme == 'default' ? Icons.check_box : Icons.check_box_outline_blank,
                        color: cardTheme == 'default'
                            ? Theme.of(context).colorScheme.primary
                            : Colors.grey,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      const Text('Default PNG Theme'),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem<String>(
                  enabled: false,
                  child: Text(
                    'Installed GNOME Themes:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: Colors.grey,
                    ),
                  ),
                ),
                for (final t in availableGnomeThemes)
                  PopupMenuItem<String>(
                    value: t.key,
                    enabled: t.isInstalled,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          cardTheme == t.key ? Icons.check_box : Icons.check_box_outline_blank,
                          color: cardTheme == t.key
                              ? Theme.of(context).colorScheme.primary
                              : (t.isInstalled ? Colors.grey : Colors.grey.shade400),
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          t.displayName,
                          style: TextStyle(
                            color: t.isInstalled ? null : Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
              ];
            },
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
      body: Container(
        // Change Comment: Added a dark green felt radial gradient background to give the
        // game board an authentic casino felt look and enhance contrast for smaller card scales.
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.center,
            radius: 1.2,
            colors: [
              Color(0xFF1E5631),
              Color(0xFF143B21),
              Color(0xFF0B2213),
            ],
          ),
        ),
        child: SafeArea(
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
                    final defaultCardWidth =
                        (constraints.maxWidth - spacing * (columns - 1)) / columns;
                    final cardWidth = defaultCardWidth * cardScale;
                    final cardHeight = cardWidth / kCardAspectRatio;
                    final boardWidth = columns * cardWidth + (columns - 1) * spacing;

                    return SingleChildScrollView(
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: SizedBox(
                          width: boardWidth,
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
                                    cardTheme: cardTheme,
                                    onTap: controller.dealFromStock,
                                  ),
                                  SizedBox(width: spacing),
                                  WastePileView(
                                    pile: game.waste,
                                    pileRef: PileRef.waste,
                                    width: cardWidth,
                                    height: cardHeight,
                                    cardTheme: cardTheme,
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
                                      cardTheme: cardTheme,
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
                                      cardTheme: cardTheme,
                                      canAccept: canAccept,
                                      onDrop: drop,
                                      onDoubleTap: doubleTap,
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
}
