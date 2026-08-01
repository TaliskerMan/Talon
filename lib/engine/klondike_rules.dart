import 'card.dart';
import 'pile.dart';

/// Pure move-legality helpers, ported from klondike.scm's
/// `is-tableau-build?` / `droppable?` logic.
class KlondikeRules {
  KlondikeRules._();

  /// Whether [cards] (bottom-first) is a legal group to lift off a tableau:
  /// every card face up, and each card one rank below (and opposite color
  /// to) the card above it — i.e. it reads as a single alternating-color
  /// descending run.
  static bool isValidRun(List<Card> cards) {
    if (cards.isEmpty) return false;
    for (final card in cards) {
      if (!card.faceUp) return false;
    }
    // cards is bottom-first, so cards[i] sits deeper (closer to the bottom
    // of the run, higher rank) than cards[i + 1] (closer to the top, one
    // rank lower).
    for (var i = 0; i < cards.length - 1; i++) {
      final deeper = cards[i];
      final shallower = cards[i + 1];
      if (deeper.isRed == shallower.isRed) return false;
      if (deeper.rank.value != shallower.rank.value + 1) return false;
    }
    return true;
  }

  /// Whether the cards of [pile] from [index] to the top form a valid,
  /// draggable run (see [isValidRun]).
  static bool isValidDragStart(TableauPile pile, int index) {
    if (index < 0 || index >= pile.cards.length) return false;
    return isValidRun(pile.cards.sublist(index));
  }

  /// The standard aisleriot double-click / autoplay target: for a face-up
  /// [card], find the foundation index it can legally land on, or null.
  static int? autoFoundationTarget(Card card, List<FoundationPile> foundations) {
    for (var i = 0; i < foundations.length; i++) {
      if (foundations[i].canAccept([card])) return i;
    }
    return null;
  }
}
