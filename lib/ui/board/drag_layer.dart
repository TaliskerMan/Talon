import '../../engine/card.dart';
import '../../engine/move.dart';

/// Payload carried by a card [Draggable] while the user drags it: the pile
/// it came from and the run being moved (bottom-first, i.e. `.first` is the
/// card that will touch the destination pile's current top card).
class CardDragData {
  final PileRef from;
  final List<Card> cards;

  const CardDragData({required this.from, required this.cards});
}
