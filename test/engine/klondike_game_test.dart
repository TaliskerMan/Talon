import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:talon/engine/card.dart';
import 'package:talon/engine/klondike_game.dart';
import 'package:talon/engine/klondike_rules.dart';
import 'package:talon/engine/move.dart';
import 'package:talon/engine/pile.dart';

void main() {
  group('deal', () {
    test('deals 28 cards into 7 tableaus with only the top card face up', () {
      final game = KlondikeGame.deal(drawMode: DrawMode.one, random: Random(1));
      for (var i = 0; i < 7; i++) {
        final pile = game.tableaus[i];
        expect(pile.cards.length, i + 1);
        for (var j = 0; j < pile.cards.length - 1; j++) {
          expect(pile.cards[j].faceUp, isFalse);
        }
        expect(pile.cards.last.faceUp, isTrue);
      }
      expect(game.stock.cards.length, 52 - 28);
      expect(game.stock.cards.every((c) => !c.faceUp), isTrue);
      expect(game.waste.cards, isEmpty);
      expect(game.foundations.every((f) => f.isEmpty), isTrue);
    });

    test('produces a full, non-duplicated 52-card deck across all piles', () {
      final game = KlondikeGame.deal(drawMode: DrawMode.one, random: Random(42));
      final all = <Card>[
        ...game.stock.cards,
        ...game.waste.cards,
        for (final f in game.foundations) ...f.cards,
        for (final t in game.tableaus) ...t.cards,
      ];
      expect(all.length, 52);
      final unique = all.map((c) => (c.suit, c.rank)).toSet();
      expect(unique.length, 52);
    });

    test('draw-one gets 2 redeals, draw-three gets unlimited redeals', () {
      final one = KlondikeGame.deal(drawMode: DrawMode.one, random: Random(1));
      final three = KlondikeGame.deal(drawMode: DrawMode.three, random: Random(1));
      expect(one.maxRedeals, 2);
      expect(three.maxRedeals, -1);
    });
  });

  group('dealFromStock', () {
    test('draw-one moves exactly one card face up to waste', () {
      var game = KlondikeGame.deal(drawMode: DrawMode.one, random: Random(1));
      final stockBefore = game.stock.cards.length;
      game = game.dealFromStock();
      expect(game.stock.cards.length, stockBefore - 1);
      expect(game.waste.cards.length, 1);
      expect(game.waste.topCard!.faceUp, isTrue);
    });

    test('draw-three moves up to three cards, deepest ends up on top', () {
      var game = KlondikeGame.deal(drawMode: DrawMode.three, random: Random(1));
      final stockCardsBefore = game.stock.cards.sublist(game.stock.cards.length - 3);
      game = game.dealFromStock();
      expect(game.waste.cards.length, 3);
      // stockCardsBefore is [deepest, middle, shallowest(top)]; after
      // drawing, the shallowest (nearest old stock top) should be first
      // played and the deepest should end up on top of waste.
      expect(game.waste.topCard, stockCardsBefore.first.copyWith(faceUp: true));
    });

    test('recycles waste back into stock once stock is empty, within redeal limit', () {
      var game = KlondikeGame.deal(drawMode: DrawMode.one, random: Random(1));
      final totalStock = game.stock.cards.length;
      for (var i = 0; i < totalStock; i++) {
        game = game.dealFromStock();
      }
      expect(game.stock.isEmpty, isTrue);
      expect(game.waste.cards.length, totalStock);

      game = game.dealFromStock(); // first redeal
      expect(game.redealsUsed, 1);
      expect(game.stock.cards.length, totalStock);
      expect(game.waste.isEmpty, isTrue);
      expect(game.stock.cards.every((c) => !c.faceUp), isTrue);
    });

    test('no-redeals-left leaves state unchanged once exhausted', () {
      var game = KlondikeGame.deal(drawMode: DrawMode.one, random: Random(1));
      final totalStock = game.stock.cards.length;
      // Exhaust stock, then use up both allowed redeals.
      for (var r = 0; r <= game.maxRedeals; r++) {
        for (var i = 0; i < totalStock; i++) {
          game = game.dealFromStock();
        }
        if (r < game.maxRedeals) game = game.dealFromStock();
      }
      expect(game.canRedeal, isFalse);
      final before = game;
      final after = game.dealFromStock();
      expect(after.stock.cards, before.stock.cards);
      expect(after.waste.cards, before.waste.cards);
    });
  });

  group('tableau/foundation move legality', () {
    test('only a king may land on an empty tableau slot', () {
      final game = _customGame(
        tableaus: [
          [const Card(Suit.hearts, Rank.king, faceUp: true)],
          [],
          [const Card(Suit.clubs, Rank.queen, faceUp: true)],
          [], [], [], [],
        ],
      );
      expect(game.canMove(PileRef.tableau(0), PileRef.tableau(1)), isTrue);
      expect(game.canMove(PileRef.tableau(2), PileRef.tableau(1)), isFalse);
    });

    test('tableau accepts opposite-color descending card', () {
      final game = _customGame(
        tableaus: [
          [const Card(Suit.spades, Rank.nine, faceUp: true)],
          [const Card(Suit.hearts, Rank.ten, faceUp: true)],
          [], [], [], [], [],
        ],
      );
      expect(game.canMove(PileRef.tableau(0), PileRef.tableau(1)), isTrue);

      final sameColor = _customGame(
        tableaus: [
          [const Card(Suit.spades, Rank.nine, faceUp: true)],
          [const Card(Suit.clubs, Rank.ten, faceUp: true)],
          [], [], [], [], [],
        ],
      );
      expect(sameColor.canMove(PileRef.tableau(0), PileRef.tableau(1)), isFalse);
    });

    test('a valid multi-card run can be moved together', () {
      final game = _customGame(
        tableaus: [
          [
            const Card(Suit.spades, Rank.nine, faceUp: true),
            const Card(Suit.hearts, Rank.eight, faceUp: true),
          ],
          [const Card(Suit.diamonds, Rank.ten, faceUp: true)],
          [], [], [], [], [],
        ],
      );
      expect(game.canMove(PileRef.tableau(0), PileRef.tableau(1), count: 2), isTrue);
      final moved = game.move(PileRef.tableau(0), PileRef.tableau(1), count: 2);
      expect(moved.tableaus[1].cards.length, 3);
      expect(moved.tableaus[0].cards, isEmpty);
    });

    test('a broken (non-alternating) run cannot be dragged as a group', () {
      final game = _customGame(
        tableaus: [
          [
            const Card(Suit.spades, Rank.nine, faceUp: true),
            const Card(Suit.clubs, Rank.eight, faceUp: true), // same color as nine
          ],
          [const Card(Suit.hearts, Rank.ten, faceUp: true)],
          [], [], [], [], [],
        ],
      );
      expect(game.canMove(PileRef.tableau(0), PileRef.tableau(1), count: 2), isFalse);
    });

    test('moving a tableau card off flips the new top card face up', () {
      final game = _customGame(
        tableaus: [
          [
            const Card(Suit.diamonds, Rank.two, faceUp: false),
            const Card(Suit.spades, Rank.king, faceUp: true),
          ],
          [], [], [], [], [], [],
        ],
      );
      final moved = game.move(PileRef.tableau(0), PileRef.tableau(1));
      expect(moved.tableaus[0].cards.single.faceUp, isTrue);
    });

    test('foundation accepts ace on empty, then ascending same-suit', () {
      final aceOnEmpty = _customGame(
        waste: [const Card(Suit.hearts, Rank.ace, faceUp: true)],
      );
      expect(aceOnEmpty.canMove(PileRef.waste, PileRef.foundation(0)), isTrue);

      final twoOnAce = _customGame(
        waste: [const Card(Suit.hearts, Rank.two, faceUp: true)],
        foundations: [
          [const Card(Suit.hearts, Rank.ace, faceUp: true)],
          [], [], [],
        ],
      );
      expect(twoOnAce.canMove(PileRef.waste, PileRef.foundation(0)), isTrue);

      final wrongSuit = _customGame(
        waste: [const Card(Suit.spades, Rank.two, faceUp: true)],
        foundations: [
          [const Card(Suit.hearts, Rank.ace, faceUp: true)],
          [], [], [],
        ],
      );
      expect(wrongSuit.canMove(PileRef.waste, PileRef.foundation(0)), isFalse);
    });

    test('only a single card may move to a foundation, never a run', () {
      final game = _customGame(
        tableaus: [
          [
            const Card(Suit.spades, Rank.three, faceUp: true),
            const Card(Suit.hearts, Rank.two, faceUp: true),
          ],
          [], [], [], [], [], [],
        ],
      );
      expect(game.canMove(PileRef.tableau(0), PileRef.foundation(0), count: 2), isFalse);
    });
  });

  group('win + auto-completable', () {
    test('isWon requires all 4 foundations at 13 cards', () {
      final full = List.generate(13, (i) => Card(Suit.hearts, Rank.values[i], faceUp: true));
      final game = _customGame(foundations: [full, full, full, full]);
      expect(game.isWon, isTrue);
    });

    test('isAutoCompletable is true only once every tableau card is face up', () {
      final notYet = _customGame(
        tableaus: [
          [
            const Card(Suit.diamonds, Rank.two, faceUp: false),
            const Card(Suit.spades, Rank.king, faceUp: true),
          ],
          [], [], [], [], [], [],
        ],
      );
      expect(notYet.isAutoCompletable, isFalse);

      final ready = _customGame(
        tableaus: [
          [const Card(Suit.spades, Rank.king, faceUp: true)],
          [], [], [], [], [], [],
        ],
      );
      expect(ready.isAutoCompletable, isTrue);
    });
  });

  group('findAnyFoundationMove', () {
    test('finds a waste-top card that can go to a foundation', () {
      final game = _customGame(waste: [const Card(Suit.clubs, Rank.ace, faceUp: true)]);
      final move = game.findAnyFoundationMove();
      expect(move, isNotNull);
      expect(move!.from, PileRef.waste);
    });

    test('returns null when no top card is foundation-legal', () {
      final game = _customGame(
        tableaus: [
          [const Card(Suit.spades, Rank.king, faceUp: true)],
          [], [], [], [], [], [],
        ],
      );
      expect(game.findAnyFoundationMove(), isNull);
    });
  });

  group('KlondikeRules.autoTableauTarget', () {
    test('finds target tableau for opposite color descending rank', () {
      final tableaus = [
        TableauPile(const [Card(Suit.spades, Rank.eight, faceUp: true)]),
        TableauPile(const [Card(Suit.hearts, Rank.seven, faceUp: true)]),
        TableauPile(const []),
      ];
      final target = KlondikeRules.autoTableauTarget(
        movingCards: const [Card(Suit.hearts, Rank.seven, faceUp: true)],
        tableaus: tableaus,
        fromTableauIndex: 1,
        isExposingHiddenCard: false,
      );
      expect(target, 0);
    });

    test('moves King to empty tableau if uncovering hidden card', () {
      final tableaus = [
        TableauPile(const [
          Card(Suit.spades, Rank.two, faceUp: false),
          Card(Suit.spades, Rank.king, faceUp: true),
        ]),
        TableauPile(const []),
      ];
      final target = KlondikeRules.autoTableauTarget(
        movingCards: const [Card(Suit.spades, Rank.king, faceUp: true)],
        tableaus: tableaus,
        fromTableauIndex: 0,
        isExposingHiddenCard: true,
      );
      expect(target, 1);
    });

    test('does not move King to empty tableau if already sitting alone on empty tableau', () {
      final tableaus = [
        TableauPile(const [Card(Suit.spades, Rank.king, faceUp: true)]),
        TableauPile(const []),
      ];
      final target = KlondikeRules.autoTableauTarget(
        movingCards: const [Card(Suit.spades, Rank.king, faceUp: true)],
        tableaus: tableaus,
        fromTableauIndex: 0,
        isExposingHiddenCard: false,
      );
      expect(target, isNull);
    });
  });
}

/// Builds a minimal, rules-consistent-enough KlondikeGame for isolated
/// legality tests, without needing a full 52-card deal.
KlondikeGame _customGame({
  List<List<Card>>? tableaus,
  List<Card>? waste,
  List<Card>? stock,
  List<List<Card>>? foundations,
}) {
  return KlondikeGame(
    drawMode: DrawMode.one,
    maxRedeals: 2,
    redealsUsed: 0,
    stock: StockPile(stock ?? const []),
    waste: WastePile(waste ?? const []),
    foundations: (foundations ?? List.generate(4, (_) => const <Card>[]))
        .map((cards) => FoundationPile(cards))
        .toList(),
    tableaus: (tableaus ?? List.generate(7, (_) => const <Card>[]))
        .map((cards) => TableauPile(cards))
        .toList(),
  );
}
