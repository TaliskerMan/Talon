import 'dart:io';
import 'package:flutter/material.dart';

import '../../engine/klondike_rules.dart';
import '../../engine/move.dart';
import '../../engine/pile.dart';
import '../../services/gnome_theme_service.dart';
import '../theme/card_assets.dart';
import 'drag_layer.dart';
import 'positioned_card.dart';

typedef CanAcceptDrop = bool Function(PileRef from, PileRef to, int count);
typedef OnDrop = void Function(PileRef from, PileRef to, int count);

class _EmptySlot extends StatelessWidget {
  final double width;
  final double height;
  final Widget? hint;
  const _EmptySlot({required this.width, required this.height, this.hint});

  @override
  Widget build(BuildContext context) {
    final outline = Theme.of(context).colorScheme.outlineVariant;
    return Container(
      width: width,
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border.all(color: outline, width: 1.5),
        borderRadius: BorderRadius.circular(width * 0.06),
      ),
      child: hint,
    );
  }
}

class StockPileView extends StatelessWidget {
  final StockPile pile;
  final bool canRedeal;
  final double width;
  final double height;
  final String cardTheme;
  final VoidCallback onTap;

  const StockPileView({
    super.key,
    required this.pile,
    required this.canRedeal,
    required this.width,
    required this.height,
    this.cardTheme = 'default',
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final backPath = GnomeThemeService.getCardImagePath(cardTheme, 'back', false);
    final Widget backImage = backPath.startsWith('assets/')
        ? Image.asset(backPath, width: width, height: height, fit: BoxFit.fill)
        : Image.file(File(backPath), width: width, height: height, fit: BoxFit.fill);

    final Widget content = pile.isNotEmpty
        ? backImage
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

class WastePileView extends StatelessWidget {
  final WastePile pile;
  final PileRef pileRef;
  final double width;
  final double height;
  final String cardTheme;
  final void Function(PileRef from) onDoubleTap;

  const WastePileView({
    super.key,
    required this.pile,
    required this.pileRef,
    required this.width,
    required this.height,
    this.cardTheme = 'default',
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
                      cardTheme: cardTheme,
                      dragRun: [fanned[i]],
                      from: pileRef,
                      onDoubleTap: () => onDoubleTap(pileRef),
                    )
                  : CardFace(card: fanned[i], width: width, height: height, cardTheme: cardTheme),
            ),
        ],
      ),
    );
  }
}

class FoundationPileView extends StatelessWidget {
  final FoundationPile pile;
  final PileRef pileRef;
  final double width;
  final double height;
  final String cardTheme;
  final CanAcceptDrop canAccept;
  final OnDrop onDrop;

  const FoundationPileView({
    super.key,
    required this.pile,
    required this.pileRef,
    required this.width,
    required this.height,
    this.cardTheme = 'default',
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
                cardTheme: cardTheme,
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

class TableauPileView extends StatelessWidget {
  final TableauPile pile;
  final PileRef pileRef;
  final double width;
  final double cardHeight;
  final String cardTheme;
  final CanAcceptDrop canAccept;
  final OnDrop onDrop;
  final void Function(PileRef from) onDoubleTap;

  const TableauPileView({
    super.key,
    required this.pile,
    required this.pileRef,
    required this.width,
    required this.cardHeight,
    this.cardTheme = 'default',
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

    return DragTarget<CardDragData>(
      onWillAcceptWithDetails: (details) =>
          canAccept(details.data.from, pileRef, details.data.cards.length),
      onAcceptWithDetails: (details) => onDrop(details.data.from, pileRef, details.data.cards.length),
      builder: (context, candidates, rejected) {
        final highlighted = candidates.isNotEmpty;
        return Container(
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
                    cardTheme: cardTheme,
                    dragRun: KlondikeRules.isValidDragStart(pile, i) ? cards.sublist(i) : null,
                    from: pileRef,
                    onDoubleTap: i == cards.length - 1 ? () => onDoubleTap(pileRef) : null,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

