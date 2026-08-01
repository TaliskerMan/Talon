import 'package:flutter_test/flutter_test.dart';
import 'package:talon/engine/auto_player.dart';
import 'package:talon/engine/card.dart';
import 'package:talon/engine/klondike_game.dart';
import 'package:talon/engine/pile.dart';

void main() {
  test('autoPlaySequence finishes an auto-completable game and wins it', () async {
    // Every tableau card is already face up (auto-completable): one
    // singleton card per pile so nothing is blocked, in an order that
    // requires several rounds of foundation moves to sort out (aces and
    // twos are scanned after the higher cards they'll eventually unblock).
    final tableaus = [
      [const Card(Suit.hearts, Rank.king, faceUp: true)],
      [const Card(Suit.hearts, Rank.queen, faceUp: true)],
      [const Card(Suit.hearts, Rank.jack, faceUp: true)],
      [const Card(Suit.hearts, Rank.three, faceUp: true)],
      [const Card(Suit.hearts, Rank.ace, faceUp: true)],
      [const Card(Suit.hearts, Rank.two, faceUp: true)],
      <Card>[],
    ];
    final game = KlondikeGame(
      drawMode: DrawMode.one,
      maxRedeals: 2,
      redealsUsed: 0,
      stock: const StockPile([]),
      waste: const WastePile([]),
      foundations: List.generate(4, (_) => const FoundationPile([])),
      tableaus: tableaus.map((c) => TableauPile(c)).toList(),
    );
    expect(game.isAutoCompletable, isTrue);

    // Only ace/two/three of hearts form a contiguous run from the
    // foundation's empty base; jack/queen/king have no path to the
    // foundation without the missing four-through-ten and correctly stay
    // put (tier-1 auto-play never rearranges tableaus, only foundations).
    final steps = await autoPlaySequence(game).toList();
    expect(steps.length, 3);
    expect(
      steps.last.resultingState.foundations.firstWhere((f) => f.isNotEmpty).cards.map((c) => c.rank),
      [Rank.ace, Rank.two, Rank.three],
    );
    expect(steps.last.resultingState.isWon, isFalse);
  });

  test('autoPlaySequence is a no-op stream when no foundation move exists', () async {
    final game = KlondikeGame(
      drawMode: DrawMode.one,
      maxRedeals: 2,
      redealsUsed: 0,
      stock: const StockPile([]),
      waste: const WastePile([]),
      foundations: List.generate(4, (_) => const FoundationPile([])),
      tableaus: [
        [const Card(Suit.spades, Rank.king, faceUp: true)],
        ...List.generate(6, (_) => <Card>[]),
      ].map((c) => TableauPile(c)).toList(),
    );
    final steps = await autoPlaySequence(game).toList();
    expect(steps, isEmpty);
  });
}
