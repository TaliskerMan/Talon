import 'dart:io';
import 'package:flutter/widgets.dart';

import '../../engine/card.dart';
import '../../services/gnome_theme_service.dart';

/// All 52 faces + back are precached or loaded dynamically per theme.
class CardAssets {
  CardAssets._();

  static const String back = 'assets/cards/back.png';

  static String pathFor(Card card, {String themeKey = 'default'}) =>
      GnomeThemeService.getCardImagePath(themeKey, card.assetKey, card.faceUp);

  static ImageProvider imageProviderFor(Card card, {String themeKey = 'default'}) {
    final path = pathFor(card, themeKey: themeKey);
    if (path.startsWith('assets/')) {
      return AssetImage(path);
    }
    return FileImage(File(path));
  }

  static List<String> get allPaths => [
        for (final suit in Suit.values)
          for (final rank in Rank.values) 'assets/cards/${suit.name}_${rank.name}.png',
        back,
      ];

  static Future<void> precacheAll(BuildContext context) async {
    await Future.wait([
      for (final path in allPaths) precacheImage(AssetImage(path), context),
    ]);
  }
}

