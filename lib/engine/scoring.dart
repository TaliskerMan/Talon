/// score = max(0, BASE - elapsedSeconds*TIME_WEIGHT) - cardsLeftOut*CARD_PENALTY
class Scoring {
  Scoring._();

  static const int base = 10000;
  static const int timeWeight = 10; // points lost per elapsed second
  static const int cardPenalty = 50; // points lost per card never played through

  static int compute({required Duration elapsed, required int cardsLeftInStockAndWaste}) {
    final timeAdjusted = base - elapsed.inSeconds * timeWeight;
    final withPenalty = (timeAdjusted < 0 ? 0 : timeAdjusted) - cardsLeftInStockAndWaste * cardPenalty;
    return withPenalty < 0 ? 0 : withPenalty;
  }
}
