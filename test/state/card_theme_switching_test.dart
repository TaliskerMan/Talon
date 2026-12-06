// Change Comment (2026-12-06, v1.0.17, CP-ChangeComments):
// Added unit and widget regression tests covering GNOME card-face theme validation,
// local 53-card PNG cache detection, SettingsController theme switching & failure
// preservation, and CardFace ImageProvider switching between AssetImage and FileImage.

import 'dart:io';

import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:talon/engine/card.dart';
import 'package:talon/persistence/local_store.dart';
import 'package:talon/services/gnome_card_theme_service.dart';
import 'package:talon/state/settings_controller.dart';
import 'package:talon/ui/board/positioned_card.dart';
import 'package:talon/ui/theme/card_assets.dart';

/// Creates a minimal valid 53-card PNG theme directory inside [cacheRoot].
Directory _populateFakeCachedTheme(Directory cacheRoot, String themeName) {
  final sourcePng = File('assets/cards/spades_ace.png').readAsBytesSync();
  final themeDir = Directory('${cacheRoot.path}/talon/themes/$themeName')
    ..createSync(recursive: true);
  for (final filename in GnomeCardThemeService.expectedCardFilenames) {
    File('${themeDir.path}/$filename').writeAsBytesSync(sourcePng);
  }
  return themeDir;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    CardAssets.clearCache();
    SharedPreferences.setMockInitialValues({});
  });

  group('GnomeCardThemeService', () {
    test('rejects path-traversal and empty theme names', () {
      expect(GnomeCardThemeService.isValidThemeName('clubkarte'), isTrue);
      expect(GnomeCardThemeService.isValidThemeName('swiss-XVII'), isTrue);
      expect(GnomeCardThemeService.isValidThemeName('anglo_poker'), isTrue);
      expect(GnomeCardThemeService.isValidThemeName(''), isFalse);
      expect(GnomeCardThemeService.isValidThemeName('.'), isFalse);
      expect(GnomeCardThemeService.isValidThemeName('..'), isFalse);
      expect(GnomeCardThemeService.isValidThemeName('../etc'), isFalse);
      expect(GnomeCardThemeService.isValidThemeName('a/b'), isFalse);
      expect(GnomeCardThemeService.isValidThemeName(r'a\b'), isFalse);
    });

    test('loads complete 53-card PNG cache directly without spawning Python', () async {
      final tempCache = Directory.systemTemp.createTempSync('talon_cache_test_');
      try {
        final themeDir = _populateFakeCachedTheme(tempCache, 'clubkarte');

        final found = GnomeCardThemeService.findCachedThemeDirectory(
          'clubkarte',
          cacheRootOverride: tempCache.path,
        );
        expect(found, equals(themeDir.path));

        // Even with a non-existent extractor script path, cached themes resolve cleanly.
        final ensured = await GnomeCardThemeService.ensureThemeExtracted(
          'clubkarte',
          cacheRootOverride: tempCache.path,
          scriptOverride: '${tempCache.path}/does_not_exist.py',
        );
        expect(ensured, equals(themeDir.path));
      } finally {
        tempCache.deleteSync(recursive: true);
      }
    });

    test('returns null for incomplete theme cache when script is unavailable', () async {
      final tempCache = Directory.systemTemp.createTempSync('talon_incomplete_test_');
      try {
        final themeDir = _populateFakeCachedTheme(tempCache, 'adler');
        File('${themeDir.path}/back.png').deleteSync();

        expect(
          GnomeCardThemeService.findCachedThemeDirectory(
            'adler',
            cacheRootOverride: tempCache.path,
          ),
          isNull,
        );

        final ensured = await GnomeCardThemeService.ensureThemeExtracted(
          'adler',
          cacheRootOverride: tempCache.path,
          scriptOverride: '${tempCache.path}/missing.py',
        );
        expect(ensured, isNull);
      } finally {
        tempCache.deleteSync(recursive: true);
      }
    });
  });

  group('SettingsController card-face switching', () {
    test('switches to custom theme, preserves active theme on failure, and resets to default',
        () async {
      final store = LocalStore();
      final controller = SettingsController(
        store,
        extractTheme: (theme) async =>
            theme == 'clubkarte' ? '/tmp/fake_themes/clubkarte' : null,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(controller.state.cardTheme, equals('default'));
      expect(controller.state.extractedThemePath, isNull);

      final switched = await controller.setCardTheme('clubkarte');
      expect(switched, isTrue);
      expect(controller.state.cardTheme, equals('clubkarte'));
      expect(controller.state.extractedThemePath, equals('/tmp/fake_themes/clubkarte'));
      expect(await store.getString('settings.card_theme'), equals('clubkarte'));

      // Failed extraction must return false and preserve the previously active theme.
      final failed = await controller.setCardTheme('broken_theme');
      expect(failed, isFalse);
      expect(controller.state.cardTheme, equals('clubkarte'));
      expect(controller.state.extractedThemePath, equals('/tmp/fake_themes/clubkarte'));

      // Switching back to default resets extractedThemePath to null.
      final reset = await controller.setCardTheme('default');
      expect(reset, isTrue);
      expect(controller.state.cardTheme, equals('default'));
      expect(controller.state.extractedThemePath, isNull);
      expect(await store.getString('settings.card_theme'), equals('default'));
    });
  });

  testWidgets('CardFace switches between AssetImage and custom theme FileImage', (tester) async {
    final tempCache = Directory.systemTemp.createTempSync('talon_widget_theme_');
    try {
      final themeDir = _populateFakeCachedTheme(tempCache, 'clubkarte');
      const aceOfSpades = Card(Suit.spades, Rank.ace, faceUp: true);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: CardFace(card: aceOfSpades, width: 100, height: 150),
          ),
        ),
      );
      final defaultImage = tester.widget<Image>(find.byType(Image));
      expect(defaultImage.image, isA<AssetImage>());

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CardFace(
              card: aceOfSpades,
              width: 100,
              height: 150,
              themePath: themeDir.path,
            ),
          ),
        ),
      );
      final themedImage = tester.widget<Image>(find.byType(Image));
      expect(themedImage.image, isA<FileImage>());
      expect(
        (themedImage.image as FileImage).file.path,
        equals('${themeDir.path}/spades_ace.png'),
      );
    } finally {
      tempCache.deleteSync(recursive: true);
    }
  });
}
