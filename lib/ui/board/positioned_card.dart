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
/// Change Comment: Converted PositionedCard to a StatefulWidget with raw pointer-down
/// timestamp tracking via Listener to eliminate gesture arena cancellation between Draggable
/// and DoubleTapGestureRecognizer on desktop mice.
class PositionedCard extends StatefulWidget {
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
  State<PositionedCard> createState() => _PositionedCardState();
}

class _PositionedCardState extends State<PositionedCard> {
  int _lastPointerDown = 0;

  void _onPointerDown(PointerDownEvent event) {
    if (widget.onDoubleTap == null) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    // Standard desktop double-click detection window (350ms) that is immune
    // to mouse jitter canceling Flutter's DoubleTapGestureRecognizer during drag recognition.
    if (now - _lastPointerDown <= 350) {
      _lastPointerDown = 0;
      widget.onDoubleTap!();
    } else {
      _lastPointerDown = now;
    }
  }

  @override
  Widget build(BuildContext context) {
    final face = RepaintBoundary(
      child: CardFace(
        card: widget.card,
        width: widget.width,
        height: widget.height,
        themePath: widget.themePath,
      ),
    );

    Widget child = face;
    if (widget.onDoubleTap != null || widget.onTap != null) {
      child = Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _onPointerDown,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onDoubleTap: widget.onDoubleTap,
          onTap: widget.onTap,
          child: child,
        ),
      );
    }

    if (widget.dragRun != null && widget.from != null) {
      child = Draggable<CardDragData>(
        data: CardDragData(from: widget.from!, cards: widget.dragRun!),
        dragAnchorStrategy: childDragAnchorStrategy,
        feedback: _DragFeedback(
          cards: widget.dragRun!,
          width: widget.width,
          height: widget.height,
          themePath: widget.themePath,
        ),
        childWhenDragging: Opacity(opacity: 0.25, child: face),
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
    // Change Comment: Wrapped drag feedback in RepaintBoundary to prevent expensive
    // repainting of card faces during 60/120fps mouse drag movements.
    return RepaintBoundary(
      child: SizedBox(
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
                  elevation: 6,
                  child: CardFace(
                    card: cards[i],
                    width: width,
                    height: height,
                    themePath: themePath,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
