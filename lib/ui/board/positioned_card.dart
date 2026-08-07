import 'dart:io';
import 'package:flutter/material.dart' hide Card;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/card.dart';
import '../../engine/move.dart';
import '../../state/settings_controller.dart';
import '../theme/card_assets.dart';
import 'drag_layer.dart';

/// Width / height of assets/cards/*.png, used to size cards without ever
/// distorting them.
const double kCardAspectRatio = 316 / 492;

class PositionedCard extends StatelessWidget {
  final Card card;
  final double width;
  final double height;
  final String cardTheme;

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
    this.cardTheme = 'default',
    this.dragRun,
    this.from,
    this.onDoubleTap,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final face = CardFace(card: card, width: width, height: height, cardTheme: cardTheme);

    Widget child = face;
    if (onDoubleTap != null || onTap != null) {
      child = GestureDetector(onDoubleTap: onDoubleTap, onTap: onTap, child: child);
    }

    if (dragRun != null && from != null) {
      child = Draggable<CardDragData>(
        data: CardDragData(from: from!, cards: dragRun!),
        feedback: _DragFeedback(cards: dragRun!, width: width, height: height, cardTheme: cardTheme),
        childWhenDragging: Opacity(opacity: 0.25, child: child),
        child: child,
      );
    }

    return child;
  }
}

class CardFace extends StatelessWidget {
  final Card card;
  final double width;
  final double height;
  final String cardTheme;

  const CardFace({
    super.key,
    required this.card,
    required this.width,
    required this.height,
    this.cardTheme = 'default',
  });

  @override
  Widget build(BuildContext context) {
    final path = CardAssets.pathFor(card, themeKey: cardTheme);
    if (path.startsWith('assets/')) {
      return Image.asset(
        path,
        width: width,
        height: height,
        fit: BoxFit.fill,
        filterQuality: FilterQuality.medium,
      );
    }
    return Image.file(
      File(path),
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
  final String cardTheme;
  const _DragFeedback({
    required this.cards,
    required this.width,
    required this.height,
    this.cardTheme = 'default',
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
                child: CardFace(card: cards[i], width: width, height: height, cardTheme: cardTheme),
              ),
            ),
        ],
      ),
    );
  }
}
