import 'dart:math';

enum Suit { hearts, diamonds, clubs, spades }

extension SuitColor on Suit {
  bool get isRed => this == Suit.hearts || this == Suit.diamonds;
  bool get isBlack => !isRed;
}

enum Rank {
  ace,
  two,
  three,
  four,
  five,
  six,
  seven,
  eight,
  nine,
  ten,
  jack,
  queen,
  king;

  /// Ace-low value, 1..13, matching aisleriot's `set-ace-low` klondike setup.
  int get value => index + 1;
}

class Card {
  final Suit suit;
  final Rank rank;
  final bool faceUp;

  const Card(this.suit, this.rank, {this.faceUp = false});

  bool get isRed => suit.isRed;
  bool get isBlack => suit.isBlack;

  Card copyWith({bool? faceUp}) => Card(suit, rank, faceUp: faceUp ?? this.faceUp);

  /// Asset key matching `assets/cards/{suit}_{rank}.png` (e.g. "hearts_king").
  String get assetKey => '${suit.name}_${rank.name}';

  static List<Card> standardDeck() => [
        for (final suit in Suit.values)
          for (final rank in Rank.values) Card(suit, rank),
      ];

  static List<Card> shuffledDeck([Random? random]) {
    final deck = standardDeck();
    deck.shuffle(random ?? Random());
    return deck;
  }

  @override
  bool operator ==(Object other) =>
      other is Card && other.suit == suit && other.rank == rank && other.faceUp == faceUp;

  @override
  int get hashCode => Object.hash(suit, rank, faceUp);

  @override
  String toString() => '${rank.name} of ${suit.name}${faceUp ? '' : ' (face down)'}';
}
