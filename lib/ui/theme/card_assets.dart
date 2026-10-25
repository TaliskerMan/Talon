import 'dart:io';
import 'package:flutter/widgets.dart';

import '../../engine/card.dart';

/// Manages resolution and precaching of card deck images for Talon.
///
/// Supports both built-in asset images ('assets/cards/*.png') and dynamic custom
/// GNOME card deck themes extracted from gnome-cards-data ('~/.cache/talon/themes/*').
///
/// Copyright (c) 2026 Chuck Talk (chuck@nordheim.online).
/// Distributed under the GNU General Public License v3.0 (GPL-3.0-or-later).
class CardAssets {
  CardAssets._();

  static const String back = 'assets/cards/back.png';
  static const String defaultBack = 'assets/cards/back.png';

  /// Resolves default asset path for card face or back.
  // Change Comment: Maintains default asset path for built-in cards.
  static String defaultPathFor(Card card) =>
      card.faceUp ? 'assets/cards/${card.assetKey}.png' : defaultBack;

  /// All 52 face paths + back path for default assets.
  static List<String> get allDefaultPaths => [
        for (final suit in Suit.values)
          for (final rank in Rank.values) 'assets/cards/${suit.name}_${rank.name}.png',
        defaultBack,
      ];

  /// In-memory cache of resolved ImageProviders to eliminate synchronous
  /// File.existsSync() filesystem overhead during rendering frames.
  static final Map<String, ImageProvider> _providerCache = {};

  /// Clears the image provider cache (e.g. when changing themes).
  static void clearCache() => _providerCache.clear();

  /// Returns an [ImageProvider] for rendering either a custom GNOME card theme file
  /// or a built-in asset image depending on whether [themeDirectory] is specified.
  /// Change Comment: Added in-memory provider caching to eliminate frame-rate jank
  /// caused by repeated synchronous File.existsSync calls.
  static ImageProvider imageProvider(Card card, {String? themeDirectory}) {
    final key = '${themeDirectory ?? "default"}:${card.assetKey}:${card.faceUp}';
    final cached = _providerCache[key];
    if (cached != null) return cached;

    ImageProvider provider;
    if (themeDirectory != null && themeDirectory.isNotEmpty) {
      final fileName = card.faceUp ? '${card.assetKey}.png' : 'back.png';
      final file = File('$themeDirectory/$fileName');
      if (file.existsSync()) {
        provider = FileImage(file);
      } else {
        provider = AssetImage(defaultPathFor(card));
      }
    } else {
      provider = AssetImage(defaultPathFor(card));
    }

    _providerCache[key] = provider;
    return provider;
  }

  /// Precaches default built-in images at app startup.
  static Future<void> precacheAll(BuildContext context) async {
    await Future.wait([
      for (final path in allDefaultPaths) precacheImage(AssetImage(path), context),
    ]);
  }
}
