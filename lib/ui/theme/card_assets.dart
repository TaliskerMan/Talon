import 'package:flutter/widgets.dart';

import '../../engine/card.dart';

/// All 52 faces + back are precached once at startup so there is never a
/// per-frame decode/rasterize that can miss and return a blank image — the
/// structural fix for aisleriot's "invisible card" rendering bug (see the
/// design plan §4).
class CardAssets {
  CardAssets._();

  static const String back = 'assets/cards/back.png';

  static String pathFor(Card card) => card.faceUp ? 'assets/cards/${card.assetKey}.png' : back;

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
