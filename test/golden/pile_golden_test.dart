import 'package:flutter/material.dart' hide Card;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:talon/engine/card.dart';
import 'package:talon/engine/move.dart';
import 'package:talon/engine/pile.dart';
import 'package:talon/ui/board/pile_widget.dart';
import 'package:talon/ui/theme/card_assets.dart';

/// Locks in every pile rendering state as a pixel-level regression gate.
/// aisleriot's "invisible card" bug was a stale-redraw defect in its custom
/// Cairo widget; the Flutter rewrite has no manual redraw path (see design
/// plan §4), and these goldens make sure a future change can't reintroduce
/// an equivalent gap — empty, single-card, and full 13-card cascades all
/// must render every card visibly.
void main() {
  const cardWidth = 100.0;
  const cardHeight = cardWidth / (316 / 492);

  Widget harness(Widget child) => ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Center(child: RepaintBoundary(child: child)),
          ),
        ),
      );

  Future<void> precache(WidgetTester tester, Widget widget) async {
    await tester.pumpWidget(harness(widget));
    final ctx = tester.element(find.byType(Scaffold));
    await tester.runAsync(() => CardAssets.precacheAll(ctx));
    await tester.pump();
  }

  testWidgets('empty tableau slot renders an outline, not a blank gap', (tester) async {
    final widget = TableauPileView(
      pile: const TableauPile([]),
      pileRef: PileRef.tableau(0),
      width: cardWidth,
      cardHeight: cardHeight,
      canAccept: (_, _, _) => false,
      onDrop: (_, _, _) {},
      onDoubleTap: (_) {},
    );
    await precache(tester, widget);
    await expectLater(find.byType(RepaintBoundary).first, matchesGoldenFile('goldens/tableau_empty.png'));
  });

  testWidgets('single face-up card tableau renders fully', (tester) async {
    final widget = TableauPileView(
      pile: const TableauPile([Card(Suit.spades, Rank.king, faceUp: true)]),
      pileRef: PileRef.tableau(0),
      width: cardWidth,
      cardHeight: cardHeight,
      canAccept: (_, _, _) => false,
      onDrop: (_, _, _) {},
      onDoubleTap: (_) {},
    );
    await precache(tester, widget);
    await expectLater(
      find.byType(RepaintBoundary).first,
      matchesGoldenFile('goldens/tableau_single_card.png'),
    );
  });

  testWidgets('full 13-card cascade renders every card, none invisible', (tester) async {
    final cards = <Card>[
      for (var i = 0; i < 13; i++)
        Card(
          i.isEven ? Suit.hearts : Suit.spades,
          Rank.values[i],
          faceUp: i >= 10, // top few face up, like a deep, mostly-played pile
        ),
    ];
    final widget = TableauPileView(
      pile: TableauPile(cards),
      pileRef: PileRef.tableau(0),
      width: cardWidth,
      cardHeight: cardHeight,
      canAccept: (_, _, _) => false,
      onDrop: (_, _, _) {},
      onDoubleTap: (_) {},
    );
    await precache(tester, widget);
    await expectLater(
      find.byType(RepaintBoundary).first,
      matchesGoldenFile('goldens/tableau_full_cascade.png'),
    );
  });

  testWidgets('mid-drag: dragged run leaves a dimmed placeholder, not a blank slot', (tester) async {
    final cards = [
      const Card(Suit.spades, Rank.nine, faceUp: true),
      const Card(Suit.hearts, Rank.eight, faceUp: true),
    ];
    final widget = TableauPileView(
      pile: TableauPile(cards),
      pileRef: PileRef.tableau(0),
      width: cardWidth,
      cardHeight: cardHeight,
      canAccept: (_, _, _) => false,
      onDrop: (_, _, _) {},
      onDoubleTap: (_) {},
    );
    await precache(tester, widget);

    final gesture = await tester.startGesture(tester.getCenter(find.byType(TableauPileView)));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.moveBy(const Offset(0, 80));
    await tester.pump(const Duration(milliseconds: 50));

    await expectLater(
      find.byType(RepaintBoundary).first,
      matchesGoldenFile('goldens/tableau_mid_drag.png'),
    );
    await gesture.up();
  });

  testWidgets('empty foundation and waste slots render outlines', (tester) async {
    final widget = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FoundationPileView(
          pile: const FoundationPile([]),
          pileRef: PileRef.foundation(0),
          width: cardWidth,
          height: cardHeight,
          canAccept: (_, _, _) => false,
          onDrop: (_, _, _) {},
        ),
        const SizedBox(width: 12),
        WastePileView(
          pile: const WastePile([]),
          pileRef: PileRef.waste,
          width: cardWidth,
          height: cardHeight,
          onDoubleTap: (_) {},
        ),
      ],
    );
    await precache(tester, widget);
    await expectLater(find.byType(RepaintBoundary).first, matchesGoldenFile('goldens/empty_slots.png'));
  });

  testWidgets('stock pile: face-down back, then empty-with-redeal-hint', (tester) async {
    final nonEmpty = StockPileView(
      pile: const StockPile([Card(Suit.clubs, Rank.two)]),
      canRedeal: false,
      width: cardWidth,
      height: cardHeight,
      onTap: () {},
    );
    await precache(tester, nonEmpty);
    await expectLater(find.byType(RepaintBoundary).first, matchesGoldenFile('goldens/stock_nonempty.png'));

    final empty = StockPileView(
      pile: const StockPile([]),
      canRedeal: true,
      width: cardWidth,
      height: cardHeight,
      onTap: () {},
    );
    await precache(tester, empty);
    await expectLater(
      find.byType(RepaintBoundary).first,
      matchesGoldenFile('goldens/stock_empty_redealable.png'),
    );
  });
}
