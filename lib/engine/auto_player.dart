import 'klondike_game.dart';
import 'move.dart';

/// Tier-1 auto-solve: once [KlondikeGame.isAutoCompletable] is true, every
/// remaining card is visible, so the game can always be finished by
/// repeatedly sending any legal top card to a foundation.
class AutoPlayStep {
  final Move move;
  final KlondikeGame resultingState;
  const AutoPlayStep(this.move, this.resultingState);
}

/// Yields one [AutoPlayStep] per move until the game is won or (as a
/// defensive guard — shouldn't happen once auto-completable) no more
/// foundation moves are available.
Stream<AutoPlayStep> autoPlaySequence(KlondikeGame game) async* {
  var current = game;
  while (!current.isWon) {
    final move = current.findAnyFoundationMove();
    if (move == null) break;
    current = current.move(move.from, move.to);
    yield AutoPlayStep(move, current);
  }
}
