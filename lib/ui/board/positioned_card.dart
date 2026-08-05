import 'package:flutter/material.dart' hide Card;

import '../../engine/card.dart';
import '../../engine/move.dart';
import '../theme/card_assets.dart';
import 'drag_layer.dart';

/// Width / height of assets/cards/*.png, used to size cards without ever
/// distorting them.
const double kCardAspectRatio = 316 / 492;

/// Widget representing a single positioned card on the game board.
///
/// Copyright (c) 2026 Chuck Talk (chuck@nordheim.online).
/// Distributed under the GNU General Public License v3.0 (GPL-3.0-or-later).
class PositionedCard extends StatelessWidget {
  final Card card;
  final double width;
  final double height;
  final String? themePath;

  /// Non-null when this card is a legal drag start; the run being dragged
  /// (bottom-first, from this card to the top of the pile).
  final List<Card>? dragRun;
  final PileRef? from;
  final VoidCallback? onDoubleTap;
  final VoidCallback? onTap;

  const PositionedCard({
    super.key,
    required this.card,
    required this.width,
    required this.height,
    this.themePath,
    this.dragRun,
    this.from,
    this.onDoubleTap,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final face = CardFace(card: card, width: width, height: height, themePath: themePath);

    Widget child = face;
    if (onDoubleTap != null || onTap != null) {
      child = GestureDetector(onDoubleTap: onDoubleTap, onTap: onTap, child: child);
    }

    if (dragRun != null && from != null) {
      child = Draggable<CardDragData>(
        data: CardDragData(from: from!, cards: dragRun!),
        feedback: _DragFeedback(cards: dragRun!, width: width, height: height, themePath: themePath),
        childWhenDragging: Opacity(opacity: 0.25, child: child),
        child: child,
      );
    }

    return child;
  }
}

/// Renders the visual representation of a card face or back, dynamically adapting
/// to built-in PNG assets or extracted GNOME card deck themes.
// Change Comment: Maintains StatelessWidget design for 100% golden test fidelity while accepting optional themePath.
class CardFace extends StatelessWidget {
  final Card card;
  final double width;
  final double height;
  final String? themePath;

  const CardFace({
    super.key,
    required this.card,
    required this.width,
    required this.height,
    this.themePath,
  });

  @override
  Widget build(BuildContext context) {
    final keyString = '${themePath ?? "default"}-${card.assetKey}-${card.faceUp}';
    if (themePath != null && themePath!.isNotEmpty) {
      return Image(
        key: ValueKey(keyString),
        image: CardAssets.imageProvider(card, themeDirectory: themePath),
        width: width,
        height: height,
        fit: BoxFit.fill,
        filterQuality: FilterQuality.medium,
      );
    }

    return Image.asset(
      CardAssets.defaultPathFor(card),
      key: ValueKey(keyString),
      width: width,
      height: height,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.medium,
    );
  }
}

class _DragFeedback extends StatelessWidget {
  final List<Card> cards; // bottom-first
  final double width;
  final double height;
  final String? themePath;

  const _DragFeedback({
    required this.cards,
    required this.width,
    required this.height,
    this.themePath,
  });

  @override
  Widget build(BuildContext context) {
    final overlap = height * 0.28;
    final totalHeight = height + overlap * (cards.length - 1);
    return SizedBox(
      width: width,
      height: totalHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < cards.length; i++)
            Positioned(
              top: overlap * i,
              child: Material(
                color: Colors.transparent,
                elevation: 4,
                child: CardFace(card: cards[i], width: width, height: height, themePath: themePath),
              ),
            ),
        ],
      ),
    );
  }
}
