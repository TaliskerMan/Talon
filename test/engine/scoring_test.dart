import 'package:flutter_test/flutter_test.dart';
import 'package:talon/engine/scoring.dart';

void main() {
  test('perfect play (no time, nothing left out) scores the base value', () {
    final score = Scoring.compute(elapsed: Duration.zero, cardsLeftInStockAndWaste: 0);
    expect(score, Scoring.base);
  });

  test('time and cards-left-out both reduce the score', () {
    final score = Scoring.compute(
      elapsed: const Duration(minutes: 3),
      cardsLeftInStockAndWaste: 10,
    );
    // 10000 - 180*10 - 10*50 = 10000 - 1800 - 500 = 7700
    expect(score, 7700);
  });

  test('score never goes negative', () {
    final score = Scoring.compute(
      elapsed: const Duration(hours: 5),
      cardsLeftInStockAndWaste: 24,
    );
    expect(score, 0);
  });
}
