import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:talon/persistence/local_store.dart';
import 'package:talon/state/settings_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SettingsController', () {
    test('defaults to cardScale = 1.0 and cardTheme = default', () async {
      SharedPreferences.setMockInitialValues({});
      final store = LocalStore();
      final controller = SettingsController(store);

      expect(controller.state.cardScale, equals(1.0));
      expect(controller.state.cardTheme, equals('default'));
    });

    test('updates cardScale and persists value clamped between 0.25 and 1.5', () async {
      SharedPreferences.setMockInitialValues({});
      final store = LocalStore();
      final controller = SettingsController(store);

      await controller.setCardScale(0.25);
      expect(controller.state.cardScale, equals(0.25));
      expect(await store.getDouble('settings.card_scale'), equals(0.25));

      // Attempt to go lower than 0.25 -> clamped to 0.25
      await controller.setCardScale(0.10);
      expect(controller.state.cardScale, equals(0.25));

      // Attempt to go higher than 1.5 -> clamped to 1.5
      await controller.setCardScale(2.0);
      expect(controller.state.cardScale, equals(1.5));
    });

    test('loads persisted cardScale on initialization', () async {
      SharedPreferences.setMockInitialValues({'settings.card_scale': 0.75});
      final store = LocalStore();
      final controller = SettingsController(store);
      // Wait for _load async execution
      await Future<void>.delayed(Duration.zero);

      expect(controller.state.cardScale, equals(0.75));
    });

    test('updates cardTheme to default and clears extractedThemePath', () async {
      SharedPreferences.setMockInitialValues({});
      final store = LocalStore();
      final controller = SettingsController(store);

      await controller.setCardTheme('default');
      expect(controller.state.cardTheme, equals('default'));
      expect(controller.state.extractedThemePath, isNull);
    });
  });
}
