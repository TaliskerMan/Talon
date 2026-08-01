import 'dart:math';

import 'card.dart';
import 'klondike_rules.dart';
import 'move.dart';
import 'pile.dart';

enum DrawMode { one, three }

/// Immutable Klondike game state. Every mutating method returns a new
/// instance; nothing here mutates in place, which is what lets the
/// controller layer keep a full undo/redo history for free.
class KlondikeGame {
  final DrawMode drawMode;
  final int maxRedeals; // -1 = unlimited, matching klondike.scm's max-redeal
  final int redealsUsed;
  final StockPile stock;
  final WastePile waste;
  final List<FoundationPile> foundations; // always length 4
  final List<TableauPile> tableaus; // always length 7

  const KlondikeGame({
    required this.drawMode,
    required this.maxRedeals,
    required this.redealsUsed,
    required this.stock,
    required this.waste,
    required this.foundations,
    required this.tableaus,
  });

  /// New shuffled deal. Draw-one games get 2 redeals (aisleriot's
  /// "Single card deals" default); draw-three games get unlimited redeals
  /// (aisleriot's "Three card deals" default).
  factory KlondikeGame.deal({required DrawMode drawMode, Random? random}) {
    final deck = Card.shuffledDeck(random);
    var cursor = 0;
    final tableaus = <TableauPile>[];
    for (var pile = 0; pile < 7; pile++) {
      final dealCount = pile + 1;
      final cards = <Card>[];
      for (var j = 0; j < dealCount; j++) {
        final faceUp = j == dealCount - 1;
        cards.add(deck[cursor++].copyWith(faceUp: faceUp));
      }
      tableaus.add(TableauPile(cards));
    }
    final stockCards = deck.sublist(cursor).map((c) => c.copyWith(faceUp: false)).toList();
    return KlondikeGame(
      drawMode: drawMode,
      maxRedeals: drawMode == DrawMode.three ? -1 : 2,
      redealsUsed: 0,
      stock: StockPile(stockCards),
      waste: const WastePile([]),
      foundations: List.generate(4, (_) => const FoundationPile([])),
      tableaus: tableaus,
    );
  }

  int get drawCount => drawMode == DrawMode.three ? 3 : 1;

  bool get isWon => foundations.every((f) => f.cards.length == 13);

  /// aisleriot's conservative "safe to autoplay" test: every tableau card
  /// is already face up, so the rest of the game is fully determined.
  bool get isAutoCompletable => tableaus.every((t) => t.cards.every((c) => c.faceUp));

  int get cardsLeftInStockAndWaste => stock.cards.length + waste.cards.length;

  bool get canRedeal =>
      stock.isEmpty && waste.isNotEmpty && (maxRedeals < 0 || redealsUsed < maxRedeals);

  bool get canDealFromStock => stock.isNotEmpty || canRedeal;

  Pile pileAt(PileRef ref) => switch (ref.kind) {
        PileKind.stock => stock,
        PileKind.waste => waste,
        PileKind.foundation => foundations[ref.index],
        PileKind.tableau => tableaus[ref.index],
      };

  KlondikeGame copyWith({
    int? redealsUsed,
    StockPile? stock,
    WastePile? waste,
    List<FoundationPile>? foundations,
    List<TableauPile>? tableaus,
  }) =>
      KlondikeGame(
        drawMode: drawMode,
        maxRedeals: maxRedeals,
        redealsUsed: redealsUsed ?? this.redealsUsed,
        stock: stock ?? this.stock,
        waste: waste ?? this.waste,
        foundations: foundations ?? this.foundations,
        tableaus: tableaus ?? this.tableaus,
      );

  /// Draw `drawCount` cards from stock to waste, or recycle waste back
  /// into stock if stock is empty and a redeal is available.
  KlondikeGame dealFromStock() {
    if (stock.isEmpty) {
      if (!canRedeal) return this;
      final recycled = waste.cards.reversed.map((c) => c.copyWith(faceUp: false)).toList();
      return copyWith(
        stock: StockPile(recycled),
        waste: const WastePile([]),
        redealsUsed: redealsUsed + 1,
      );
    }
    final n = min(drawCount, stock.cards.length);
    final len = stock.cards.length;
    // Deepest-of-the-n first, so the shallowest (nearest the top of stock)
    // ends up on top of the waste pile after all n are turned over.
    final segment = stock.cards.sublist(len - n, len);
    final drawnInOrder = segment.reversed.map((c) => c.copyWith(faceUp: true)).toList();
    return copyWith(
      stock: StockPile(stock.cards.sublist(0, len - n)),
      waste: WastePile([...waste.cards, ...drawnInOrder]),
    );
  }

  List<Card> _cardsAt(PileRef ref, int count) {
    final cards = pileAt(ref).cards;
    return cards.sublist(cards.length - count);
  }

  /// Whether moving the top [count] cards of [from] onto [to] is legal.
  bool canMove(PileRef from, PileRef to, {int count = 1}) {
    if (from == to) return false;
    final sourcePile = pileAt(from);
    if (count <= 0 || count > sourcePile.cards.length) return false;

    if (from.kind == PileKind.waste || from.kind == PileKind.foundation) {
      if (count != 1) return false;
    }
    if (from.kind == PileKind.tableau) {
      final startIndex = sourcePile.cards.length - count;
      if (!KlondikeRules.isValidDragStart(sourcePile as TableauPile, startIndex)) {
        return false;
      }
    }

    final moving = _cardsAt(from, count);
    final destination = pileAt(to);
    return switch (destination) {
      FoundationPile f => f.canAccept(moving),
      TableauPile t => t.canAccept(moving),
      _ => false,
    };
  }

  /// Applies an already-validated move. Callers should check [canMove]
  /// first (the UI does, to decide whether a drop is even accepted).
  KlondikeGame move(PileRef from, PileRef to, {int count = 1}) {
    final moving = _cardsAt(from, count);
    var next = _removeTop(from, count);
    next = next._addTo(to, moving);
    return next;
  }

  KlondikeGame _removeTop(PileRef ref, int count) {
    switch (ref.kind) {
      case PileKind.stock:
        final cards = stock.cards;
        return copyWith(stock: StockPile(cards.sublist(0, cards.length - count)));
      case PileKind.waste:
        final cards = waste.cards;
        return copyWith(waste: WastePile(cards.sublist(0, cards.length - count)));
      case PileKind.foundation:
        final piles = [...foundations];
        final cards = piles[ref.index].cards;
        piles[ref.index] = FoundationPile(cards.sublist(0, cards.length - count));
        return copyWith(foundations: piles);
      case PileKind.tableau:
        final piles = [...tableaus];
        final cards = piles[ref.index].cards;
        var remaining = cards.sublist(0, cards.length - count);
        if (remaining.isNotEmpty && !remaining.last.faceUp) {
          remaining = [...remaining.sublist(0, remaining.length - 1), remaining.last.copyWith(faceUp: true)];
        }
        piles[ref.index] = TableauPile(remaining);
        return copyWith(tableaus: piles);
    }
  }

  KlondikeGame _addTo(PileRef ref, List<Card> cards) {
    switch (ref.kind) {
      case PileKind.stock:
        return copyWith(stock: StockPile([...stock.cards, ...cards]));
      case PileKind.waste:
        return copyWith(waste: WastePile([...waste.cards, ...cards]));
      case PileKind.foundation:
        final piles = [...foundations];
        piles[ref.index] = FoundationPile([...piles[ref.index].cards, ...cards]);
        return copyWith(foundations: piles);
      case PileKind.tableau:
        final piles = [...tableaus];
        piles[ref.index] = TableauPile([...piles[ref.index].cards, ...cards]);
        return copyWith(tableaus: piles);
    }
  }

  /// aisleriot's `button-double-clicked` / autoplay-foundations: find a
  /// single legal waste-top or tableau-top -> foundation move, if any.
  Move? findAnyFoundationMove() {
    if (waste.isNotEmpty) {
      final card = waste.topCard!;
      final target = KlondikeRules.autoFoundationTarget(card, foundations);
      if (target != null) return Move(from: PileRef.waste, to: PileRef.foundation(target));
    }
    for (var i = 0; i < tableaus.length; i++) {
      final pile = tableaus[i];
      if (pile.isEmpty) continue;
      final card = pile.topCard!;
      final target = KlondikeRules.autoFoundationTarget(card, foundations);
      if (target != null) {
        return Move(from: PileRef.tableau(i), to: PileRef.foundation(target));
      }
    }
    return null;
  }
}
