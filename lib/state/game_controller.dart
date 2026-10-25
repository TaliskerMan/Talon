import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../audio/sound_service.dart';
import '../engine/auto_player.dart';
import '../engine/klondike_game.dart';
import '../engine/klondike_rules.dart';
import '../engine/move.dart';
import '../engine/scoring.dart';
import 'settings_controller.dart';
import 'stats_repository.dart';

class GameState {
  final KlondikeGame game;
  final List<KlondikeGame> history;
  final DateTime startedAt;
  final Duration elapsed;
  final bool isAutoSolving;

  /// Cards still in stock+waste at the moment the game first became
  /// auto-completable (see KlondikeGame.isAutoCompletable) — captured once,
  /// on that transition, since by the time the game is actually won stock
  /// and waste are always empty. This is the scoring formula's
  /// cardsLeftInStockAndWaste input (see engine/scoring.dart).
  final int? cardsLeftOutAtDeterminism;
  final int? lastScore;

  const GameState({
    required this.game,
    required this.startedAt,
    this.history = const [],
    this.elapsed = Duration.zero,
    this.isAutoSolving = false,
    this.cardsLeftOutAtDeterminism,
    this.lastScore,
  });

  GameState copyWith({
    KlondikeGame? game,
    List<KlondikeGame>? history,
    Duration? elapsed,
    bool? isAutoSolving,
    int? cardsLeftOutAtDeterminism,
    int? lastScore,
  }) =>
      GameState(
        game: game ?? this.game,
        startedAt: startedAt,
        history: history ?? this.history,
        elapsed: elapsed ?? this.elapsed,
        isAutoSolving: isAutoSolving ?? this.isAutoSolving,
        cardsLeftOutAtDeterminism: cardsLeftOutAtDeterminism ?? this.cardsLeftOutAtDeterminism,
        lastScore: lastScore ?? this.lastScore,
      );
}

class GameController extends StateNotifier<GameState> {
  final Ref _ref;
  Timer? _ticker;

  GameController(this._ref, {required DrawMode drawMode})
      : super(GameState(game: KlondikeGame.deal(drawMode: drawMode), startedAt: DateTime.now())) {
    _startTicker();
    _ref.read(statsRepositoryProvider).recordGameStarted(drawMode);
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (state.isAutoSolving || state.game.isWon) return;
      state = state.copyWith(elapsed: DateTime.now().difference(state.startedAt));
    });
  }

  void newGame(DrawMode drawMode) {
    state = GameState(game: KlondikeGame.deal(drawMode: drawMode), startedAt: DateTime.now());
    _ref.read(statsRepositoryProvider).recordGameStarted(drawMode);
  }

  void dealFromStock() {
    if (!state.game.canDealFromStock) return;
    _push(state.game.dealFromStock());
  }

  bool tryMove(PileRef from, PileRef to, {int count = 1}) {
    if (!state.game.canMove(from, to, count: count)) return false;
    _push(state.game.move(from, to, count: count));
    return true;
  }

  /// Change Comment: Enhanced doubleClick to support count and intelligently fallback
  /// to valid tableau stacks when a foundation target is not available.
  /// Solitaire double-click shortcut: moves the card or run to an eligible
  /// foundation pile (first priority), or to an eligible tableau stack (second priority).
  bool doubleClick(PileRef from, {int count = 1}) {
    final pile = state.game.pileAt(from);
    if (pile.isEmpty || count <= 0 || count > pile.cards.length) return false;

    // 1. Single-card moves prioritize foundation stacks.
    if (count == 1) {
      final foundationTarget =
          KlondikeRules.autoFoundationTarget(pile.topCard!, state.game.foundations);
      if (foundationTarget != null) {
        return tryMove(from, PileRef.foundation(foundationTarget), count: 1);
      }
    }

    // 2. Next, check if the cards can legally build onto a tableau pile.
    final movingCards = pile.cards.sublist(pile.cards.length - count);
    final fromTableau = from.kind == PileKind.tableau ? from.index : null;
    final isExposing = from.kind == PileKind.tableau
        ? (pile.cards.length > count &&
            !pile.cards[pile.cards.length - count - 1].faceUp)
        : false;

    final tableauTarget = KlondikeRules.autoTableauTarget(
      movingCards: movingCards,
      tableaus: state.game.tableaus,
      fromTableauIndex: fromTableau,
      isExposingHiddenCard: isExposing,
    );
    if (tableauTarget != null) {
      return tryMove(from, PileRef.tableau(tableauTarget), count: count);
    }

    // 3. Fallback: If a run was clicked but could not move to a tableau, check
    // if the topmost single card can jump to a foundation.
    if (count > 1) {
      final foundationTarget =
          KlondikeRules.autoFoundationTarget(pile.topCard!, state.game.foundations);
      if (foundationTarget != null) {
        return tryMove(from, PileRef.foundation(foundationTarget), count: 1);
      }
    }

    return false;
  }

  Future<void> autoSolve({Duration stepDelay = const Duration(milliseconds: 180)}) async {
    if (!state.game.isAutoCompletable || state.isAutoSolving) return;
    state = state.copyWith(isAutoSolving: true);
    await for (final step in autoPlaySequence(state.game)) {
      _push(step.resultingState);
      await Future<void>.delayed(stepDelay);
    }
    state = state.copyWith(isAutoSolving: false);
  }

  void undo() {
    if (state.history.isEmpty) return;
    final history = [...state.history];
    final previous = history.removeLast();
    state = state.copyWith(game: previous, history: history);
  }

  void _push(KlondikeGame next) {
    final becameAutoCompletable = !state.game.isAutoCompletable && next.isAutoCompletable;
    state = state.copyWith(
      game: next,
      history: [...state.history, state.game],
      cardsLeftOutAtDeterminism: becameAutoCompletable ? next.cardsLeftInStockAndWaste : null,
    );
    if (_soundEnabled) _ref.read(soundServiceProvider).slide();
    _maybeRecordWin();
  }

  bool get _soundEnabled => _ref.read(settingsControllerProvider).soundEnabled;

  void _maybeRecordWin() {
    if (!state.game.isWon || state.lastScore != null) return;
    final cardsLeftOut = state.cardsLeftOutAtDeterminism ?? 0;
    final score = Scoring.compute(elapsed: state.elapsed, cardsLeftInStockAndWaste: cardsLeftOut);
    state = state.copyWith(lastScore: score);
    if (_soundEnabled) _ref.read(soundServiceProvider).victory();
    _ref.read(statsRepositoryProvider).recordWin(GameResult(
          drawMode: state.game.drawMode,
          elapsedSeconds: state.elapsed.inSeconds,
          cardsLeftOut: cardsLeftOut,
          score: score,
          timestamp: DateTime.now(),
        ));
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}

final gameControllerProvider = StateNotifierProvider<GameController, GameState>((ref) {
  final initialDrawMode = ref.read(settingsControllerProvider).drawMode;
  return GameController(ref, drawMode: initialDrawMode);
});
