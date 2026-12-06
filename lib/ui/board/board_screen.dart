import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/move.dart';
import '../../services/gnome_card_theme_service.dart';
import '../../services/talon_logger.dart';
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

/// Primary board screen for Talon Klondike solitaire.
///
/// Features dynamic card scaling, optional GNOME card deck theme switching,
/// auto-solve banner, and authentic casino felt layout.
///
/// Copyright (c) 2026 Chuck Talk (chuck@nordheim.online).
/// Distributed under the GNU General Public License v3.0 (GPL-3.0-or-later).
class BoardScreen extends ConsumerStatefulWidget {
  const BoardScreen({super.key});

  @override
  ConsumerState<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends ConsumerState<BoardScreen> {
  List<String> _installedGnomeThemes = [];

  @override
  void initState() {
    super.initState();
    _loadGnomeThemes();
  }

  /// Discovers installed GNOME card deck themes on the host system.
  // Change Comment: Added theme discovery loader for installed gnome-cards-data packages.
  Future<void> _loadGnomeThemes() async {
    final themes = await GnomeCardThemeService.getAvailableThemes();
    if (mounted) {
      setState(() {
        _installedGnomeThemes = themes;
      });
    }
  }

  /// Handles card deck theme selection and displays a visible notice if extraction fails.
  // Change Comment (2026-12-06, v1.0.17, CP-ChangeComments): Surface feedback via SnackBar
  // when a card-face theme fails to load instead of silently leaving default cards unchanged.
  Future<void> _onSelectCardTheme(String theme) async {
    final applied = await ref.read(settingsControllerProvider.notifier).setCardTheme(theme);
    if (!applied && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not load card theme "$theme". Ensure gnome-cards-data and Python Rsvg '
            'dependencies are installed (details: ${TalonLogger.logFilePath}).',
          ),
        ),
      );
    }
  }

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
    final currentTheme = ref.watch(settingsControllerProvider.select((s) => s.cardTheme));
    final themePath = ref.watch(settingsControllerProvider.select((s) => s.extractedThemePath));

    bool canAccept(PileRef from, PileRef to, int count) => game.canMove(from, to, count: count);
    void drop(PileRef from, PileRef to, int count) => controller.tryMove(from, to, count: count);
    // Change Comment: Supported optional count parameter to enable double-clicking multi-card runs to tableau or foundation.
    void doubleTap(PileRef from, {int count = 1}) => controller.doubleClick(from, count: count);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.equal, control: true): () =>
            ref.read(settingsControllerProvider.notifier).setCardScale(cardScale + 0.1),
        const SingleActivator(LogicalKeyboardKey.minus, control: true): () =>
            ref.read(settingsControllerProvider.notifier).setCardScale(cardScale - 0.1),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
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
              // Change Comment (2026-12-06, v1.0.17): Use checked radio indicator on Default theme
              // as well and invoke `_onSelectCardTheme` so failed theme switches surface user feedback.
              PopupMenuButton<String>(
                tooltip: 'Card Deck Theme (${currentTheme == 'default' ? 'Default' : 'GNOME: $currentTheme'})',
                icon: const Icon(Icons.style),
                onSelected: _onSelectCardTheme,
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'default',
                    child: Row(
                      children: [
                        Icon(
                          currentTheme == 'default'
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          size: 16,
                          color: currentTheme == 'default' ? Colors.blueAccent : Colors.grey,
                        ),
                        const SizedBox(width: 8),
                        const Text('Default PNG Theme'),
                      ],
                    ),
                  ),
                  if (_installedGnomeThemes.isNotEmpty) ...[
                    const PopupMenuDivider(),
                    const PopupMenuItem(
                      enabled: false,
                      child: Text(
                        'Installed GNOME Themes:',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ),
                    for (final gnomeTheme in _installedGnomeThemes)
                      PopupMenuItem(
                        value: gnomeTheme,
                        child: Row(
                          children: [
                            Icon(
                              currentTheme == gnomeTheme ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                              size: 16,
                              color: currentTheme == gnomeTheme ? Colors.blueAccent : Colors.grey,
                            ),
                            const SizedBox(width: 8),
                            Text('GNOME: $gnomeTheme'),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
              IconButton(
                tooltip: 'Zoom Out (Smaller cards - Ctrl+-)',
                icon: const Icon(Icons.zoom_out),
                onPressed: cardScale > 0.25
                    ? () => ref
                        .read(settingsControllerProvider.notifier)
                        .setCardScale(cardScale - 0.1)
                    : null,
              ),
              IconButton(
                tooltip: 'Zoom In (Larger cards - Ctrl+=)',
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
                          // Change Comment: Compute minTableauHeight so drop targets extend down the column
                          // preventing drag bounce-backs on short or empty tableau columns.
                          final minTableauHeight = constraints.maxHeight.isFinite
                              ? math.max(cardHeight * 3.5, constraints.maxHeight - cardHeight - 60.0)
                              : cardHeight * 4.0;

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
                                          themePath: themePath,
                                          onTap: controller.dealFromStock,
                                        ),
                                        SizedBox(width: spacing),
                                        WastePileView(
                                          pile: game.waste,
                                          pileRef: PileRef.waste,
                                          width: cardWidth,
                                          height: cardHeight,
                                          themePath: themePath,
                                          onDoubleTap: (from) => doubleTap(from, count: 1),
                                        ),
                                        const Spacer(),
                                        for (var i = 0; i < 4; i++) ...[
                                          if (i > 0) SizedBox(width: spacing),
                                          FoundationPileView(
                                            pile: game.foundations[i],
                                            pileRef: PileRef.foundation(i),
                                            width: cardWidth,
                                            height: cardHeight,
                                            themePath: themePath,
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
                                            minHeight: minTableauHeight,
                                            themePath: themePath,
                                            canAccept: canAccept,
                                            onDrop: drop,
                                            onDoubleTap: (from, count) => doubleTap(from, count: count),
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
        ),
      ),
    );
  }
}
