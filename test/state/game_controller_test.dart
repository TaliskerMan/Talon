import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:talon/audio/sound_service.dart';
import 'package:talon/engine/card.dart';
import 'package:talon/engine/klondike_game.dart';
import 'package:talon/engine/move.dart';
import 'package:talon/engine/pile.dart';
import 'package:talon/state/game_controller.dart';

class _NoOpSoundService implements SoundService {
  @override
  Future<void> slide() async {}

  @override
  Future<void> victory() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('GameController.doubleClick', () {
    late ProviderContainer container;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      container = ProviderContainer(
        overrides: [
          soundServiceProvider.overrideWithValue(_NoOpSoundService()),
        ],
      );
    });

    tearDown(() async {
      await Future<void>.delayed(Duration.zero);
      container.dispose();
    });

    test('prioritizes foundation move when ace is double-clicked', () {
      final controller = container.read(gameControllerProvider.notifier);
      final customGame = KlondikeGame(
        drawMode: DrawMode.one,
        maxRedeals: 2,
        redealsUsed: 0,
        stock: const StockPile([]),
        waste: const WastePile([]),
        foundations: List.generate(4, (_) => const FoundationPile([])),
        tableaus: [
          const TableauPile([Card(Suit.hearts, Rank.ace, faceUp: true)]),
          ...List.generate(6, (_) => const TableauPile([])),
        ],
      );
      controller.state = controller.state.copyWith(game: customGame);

      final success = controller.doubleClick(PileRef.tableau(0), count: 1);
      expect(success, isTrue);
      expect(controller.state.game.foundations[0].topCard,
          const Card(Suit.hearts, Rank.ace, faceUp: true));
      expect(controller.state.game.tableaus[0].isEmpty, isTrue);
    });

    test('falls back to tableau build when foundation move is unavailable', () {
      final controller = container.read(gameControllerProvider.notifier);
      final customGame = KlondikeGame(
        drawMode: DrawMode.one,
        maxRedeals: 2,
        redealsUsed: 0,
        stock: const StockPile([]),
        waste: const WastePile([]),
        foundations: List.generate(4, (_) => const FoundationPile([])),
        tableaus: [
          const TableauPile([Card(Suit.spades, Rank.eight, faceUp: true)]),
          const TableauPile([Card(Suit.hearts, Rank.seven, faceUp: true)]),
          ...List.generate(5, (_) => const TableauPile([])),
        ],
      );
      controller.state = controller.state.copyWith(game: customGame);

      // 7 of hearts cannot go to foundation (needs Ace first), so it should jump to 8 of spades
      final success = controller.doubleClick(PileRef.tableau(1), count: 1);
      expect(success, isTrue);
      expect(controller.state.game.tableaus[0].cards.length, equals(2));
      expect(controller.state.game.tableaus[0].topCard,
          const Card(Suit.hearts, Rank.seven, faceUp: true));
      expect(controller.state.game.tableaus[1].isEmpty, isTrue);
    });

    test('supports double-clicking multi-card runs to move them to valid tableau', () {
      final controller = container.read(gameControllerProvider.notifier);
      final customGame = KlondikeGame(
        drawMode: DrawMode.one,
        maxRedeals: 2,
        redealsUsed: 0,
        stock: const StockPile([]),
        waste: const WastePile([]),
        foundations: List.generate(4, (_) => const FoundationPile([])),
        tableaus: [
          const TableauPile([Card(Suit.spades, Rank.eight, faceUp: true)]),
          const TableauPile([
            Card(Suit.hearts, Rank.seven, faceUp: true),
            Card(Suit.spades, Rank.six, faceUp: true),
          ]),
          ...List.generate(5, (_) => const TableauPile([])),
        ],
      );
      controller.state = controller.state.copyWith(game: customGame);

      // Double-clicking the 7 of hearts with count=2 moves both 7 and 6 onto the 8 of spades
      final success = controller.doubleClick(PileRef.tableau(1), count: 2);
      expect(success, isTrue);
      expect(controller.state.game.tableaus[0].cards.length, equals(3));
      expect(controller.state.game.tableaus[0].topCard,
          const Card(Suit.spades, Rank.six, faceUp: true));
      expect(controller.state.game.tableaus[1].isEmpty, isTrue);
    });

    test('waste card double-click jumps to tableau when foundation is unavailable', () {
      final controller = container.read(gameControllerProvider.notifier);
      final customGame = KlondikeGame(
        drawMode: DrawMode.one,
        maxRedeals: 2,
        redealsUsed: 0,
        stock: const StockPile([]),
        waste: const WastePile([Card(Suit.diamonds, Rank.four, faceUp: true)]),
        foundations: List.generate(4, (_) => const FoundationPile([])),
        tableaus: [
          const TableauPile([Card(Suit.clubs, Rank.five, faceUp: true)]),
          ...List.generate(6, (_) => const TableauPile([])),
        ],
      );
      controller.state = controller.state.copyWith(game: customGame);

      final success = controller.doubleClick(PileRef.waste, count: 1);
      expect(success, isTrue);
      expect(controller.state.game.tableaus[0].topCard,
          const Card(Suit.diamonds, Rank.four, faceUp: true));
      expect(controller.state.game.waste.isEmpty, isTrue);
    });
  });
}
