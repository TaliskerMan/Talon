import 'dart:math' as math;
import 'package:flutter/material.dart' hide Card;

import '../../engine/card.dart';
import '../../engine/klondike_rules.dart';
import '../../engine/move.dart';
import '../../engine/pile.dart';
import '../theme/card_assets.dart';
import 'drag_layer.dart';
import 'positioned_card.dart';

typedef CanAcceptDrop = bool Function(PileRef from, PileRef to, int count);
typedef OnDrop = void Function(PileRef from, PileRef to, int count);

/// Renders an empty pile placeholder outline.
class _EmptySlot extends StatelessWidget {
  final double width;
  final double height;
  final Widget? hint;
  const _EmptySlot({required this.width, required this.height, this.hint});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(width * 0.08),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35), width: 1.5),
      ),
      child: hint,
    );
  }
}

/// Renders the stock pile.
// Change Comment: Added optional themePath to StockPileView for custom GNOME card back rendering.
class StockPileView extends StatelessWidget {
  final StockPile pile;
  final bool canRedeal;
  final double width;
  final double height;
  final String? themePath;
  final VoidCallback onTap;

  const StockPileView({
    super.key,
    required this.pile,
    required this.canRedeal,
    required this.width,
    required this.height,
    this.themePath,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Widget content = pile.isNotEmpty
        ? (themePath != null && themePath!.isNotEmpty
            ? Image(
                key: ValueKey('${themePath!}-back'),
                image: CardAssets.imageProvider(
                  const Card(Suit.spades, Rank.ace, faceUp: false),
                  themeDirectory: themePath,
                ),
                width: width,
                height: height,
                fit: BoxFit.fill,
              )
            : Image.asset(
                CardAssets.back,
                key: const ValueKey('default-back'),
                width: width,
                height: height,
                fit: BoxFit.fill,
              ))
        : _EmptySlot(
            width: width,
            height: height,
            hint: canRedeal
                ? Icon(Icons.refresh, color: Theme.of(context).colorScheme.outlineVariant)
                : null,
          );
    return GestureDetector(onTap: onTap, child: content);
  }
}

/// Renders the waste pile.
// Change Comment: Added optional themePath to WastePileView.
class WastePileView extends StatelessWidget {
  final WastePile pile;
  final PileRef pileRef;
  final double width;
  final double height;
  final String? themePath;
  final void Function(PileRef from) onDoubleTap;

  const WastePileView({
    super.key,
    required this.pile,
    required this.pileRef,
    required this.width,
    required this.height,
    this.themePath,
    required this.onDoubleTap,
  });

  @override
  Widget build(BuildContext context) {
    if (pile.isEmpty) return _EmptySlot(width: width, height: height);

    final fanCount = pile.cards.length < 3 ? pile.cards.length : 3;
    final fanned = pile.cards.sublist(pile.cards.length - fanCount);
    final step = width * 0.22;
    final totalWidth = width + step * (fanned.length - 1);

    return SizedBox(
      width: totalWidth,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < fanned.length; i++)
            Positioned(
              left: step * i,
              child: i == fanned.length - 1
                  ? PositionedCard(
                      card: fanned[i],
                      width: width,
                      height: height,
                      themePath: themePath,
                      dragRun: [fanned[i]],
                      from: pileRef,
                      onDoubleTap: () => onDoubleTap(pileRef),
                    )
                  : CardFace(card: fanned[i], width: width, height: height, themePath: themePath),
            ),
        ],
      ),
    );
  }
}

/// Renders a foundation pile.
// Change Comment: Added optional themePath to FoundationPileView.
class FoundationPileView extends StatelessWidget {
  final FoundationPile pile;
  final PileRef pileRef;
  final double width;
  final double height;
  final String? themePath;
  final CanAcceptDrop canAccept;
  final OnDrop onDrop;

  const FoundationPileView({
    super.key,
    required this.pile,
    required this.pileRef,
    required this.width,
    required this.height,
    this.themePath,
    required this.canAccept,
    required this.onDrop,
  });

  @override
  Widget build(BuildContext context) {
    return DragTarget<CardDragData>(
      onWillAcceptWithDetails: (details) =>
          canAccept(details.data.from, pileRef, details.data.cards.length),
      onAcceptWithDetails: (details) => onDrop(details.data.from, pileRef, details.data.cards.length),
      builder: (context, candidates, rejected) {
        final highlighted = candidates.isNotEmpty;
        final content = pile.isEmpty
            ? _EmptySlot(width: width, height: height)
            : PositionedCard(
                card: pile.topCard!,
                width: width,
                height: height,
                themePath: themePath,
                dragRun: [pile.topCard!],
                from: pileRef,
              );
        if (!highlighted) return content;
        return Container(
          decoration: BoxDecoration(
            border: Border.all(color: Theme.of(context).colorScheme.primary, width: 2),
            borderRadius: BorderRadius.circular(width * 0.08),
          ),
          child: content,
        );
      },
    );
  }
}

/// Renders a tableau pile.
// Change Comment: Added minHeight to extend DragTarget drop hit area down the column
// and updated onDoubleTap to pass the card count for multi-card tableau runs.
class TableauPileView extends StatelessWidget {
  final TableauPile pile;
  final PileRef pileRef;
  final double width;
  final double cardHeight;
  final double? minHeight;
  final String? themePath;
  final CanAcceptDrop canAccept;
  final OnDrop onDrop;

  /// Callback triggered when a card or run in the tableau is double tapped or double clicked.
  final void Function(PileRef from, int count) onDoubleTap;

  const TableauPileView({
    super.key,
    required this.pile,
    required this.pileRef,
    required this.width,
    required this.cardHeight,
    this.minHeight,
    this.themePath,
    required this.canAccept,
    required this.onDrop,
    required this.onDoubleTap,
  });

  double _offsetFor(int index) {
    final hiddenStep = cardHeight * 0.14;
    final visibleStep = cardHeight * 0.32;
    var offset = 0.0;
    for (var i = 0; i < index; i++) {
      offset += pile.cards[i].faceUp ? visibleStep : hiddenStep;
    }
    return offset;
  }

  @override
  Widget build(BuildContext context) {
    final cards = pile.cards;
    final stackHeight = cards.isEmpty ? cardHeight : _offsetFor(cards.length - 1) + cardHeight;
    final targetHeight = minHeight != null ? math.max(stackHeight, minHeight!) : stackHeight;

    return DragTarget<CardDragData>(
      hitTestBehavior: HitTestBehavior.translucent,
      onWillAcceptWithDetails: (details) =>
          canAccept(details.data.from, pileRef, details.data.cards.length),
      onAcceptWithDetails: (details) => onDrop(details.data.from, pileRef, details.data.cards.length),
      builder: (context, candidates, rejected) {
        final highlighted = candidates.isNotEmpty;
        return SizedBox(
          width: width,
          height: targetHeight,
          child: Align(
            alignment: Alignment.topCenter,
            child: Container(
              width: width,
              height: stackHeight,
              decoration: highlighted
                  ? BoxDecoration(
                      border: Border.all(color: Theme.of(context).colorScheme.primary, width: 2),
                      borderRadius: BorderRadius.circular(width * 0.06),
                    )
                  : null,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (cards.isEmpty) _EmptySlot(width: width, height: cardHeight),
                  for (var i = 0; i < cards.length; i++)
                    Positioned(
                      top: _offsetFor(i),
                      child: PositionedCard(
                        card: cards[i],
                        width: width,
                        height: cardHeight,
                        themePath: themePath,
                        dragRun: KlondikeRules.isValidDragStart(pile, i) ? cards.sublist(i) : null,
                        from: pileRef,
                        onDoubleTap: cards[i].faceUp ? () => onDoubleTap(pileRef, cards.length - i) : null,
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
