import 'card.dart';

/// A pile's cards are stored bottom-first: index 0 is the bottom of the
/// pile, and `.last` is the top (frontmost, playable/visible) card.
sealed class Pile {
  const Pile();

  List<Card> get cards;

  bool get isEmpty => cards.isEmpty;
  bool get isNotEmpty => cards.isNotEmpty;
  Card? get topCard => cards.isEmpty ? null : cards.last;
}

class StockPile extends Pile {
  @override
  final List<Card> cards;
  const StockPile(this.cards);
}

class WastePile extends Pile {
  @override
  final List<Card> cards;
  const WastePile(this.cards);
}

class FoundationPile extends Pile {
  @override
  final List<Card> cards;
  const FoundationPile(this.cards);

  /// Foundations only ever accept a single face-up card: an ace onto an
  /// empty foundation, or the next rank of the same suit.
  bool canAccept(List<Card> movingStack) {
    if (movingStack.length != 1) return false;
    final card = movingStack.single;
    if (!card.faceUp) return false;
    if (isEmpty) return card.rank == Rank.ace;
    final top = topCard!;
    return card.suit == top.suit && card.rank.value == top.rank.value + 1;
  }
}

class TableauPile extends Pile {
  @override
  final List<Card> cards;
  const TableauPile(this.cards);

  /// `movingStack` is ordered bottom-first, so `.first` is the card that
  /// will land on top of this pile's current top card.
  bool canAccept(List<Card> movingStack) {
    if (movingStack.isEmpty) return false;
    if (!movingStack.every((c) => c.faceUp)) return false;
    final incoming = movingStack.first;
    if (isEmpty) return incoming.rank == Rank.king;
    final top = topCard!;
    return top.isRed != incoming.isRed && top.rank.value == incoming.rank.value + 1;
  }
}
