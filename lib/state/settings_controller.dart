// Change Comment (2026-12-06, v1.0.17, CP-ChangeComments / CP-Logging):
// Updated SettingsController.setCardTheme to return bool indicating whether theme
// extraction succeeded, preserve the active theme on failure instead of silently
// resetting extractedThemePath to null, allow injecting a theme extractor for unit
// testing, and fall back cleanly to 'default' during _load() if a saved theme fails.

import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/klondike_game.dart';
import '../persistence/local_store.dart';
import '../services/gnome_card_theme_service.dart';
import '../services/talon_logger.dart';
import '../ui/theme/card_assets.dart';

/// Function signature for resolving or extracting a GNOME card theme directory.
typedef ThemeExtractor = Future<String?> Function(String themeName);

/// Holds application-wide settings state including draw mode, sound preference,
/// card scale factor, and active GNOME card deck theme.
///
/// Copyright (c) 2026 Chuck Talk (chuck@nordheim.online).
/// Distributed under the GNU General Public License v3.0 (GPL-3.0-or-later).
class Settings {
  final DrawMode drawMode;
  final bool soundEnabled;

  // Change Comment: Added cardScale to allow players on large/high-resolution monitors
  // (such as 43-inch screens) to shrink card size down to 25% or adjust as desired.
  final double cardScale;

  // Change Comment: Added cardTheme and extractedThemePath for optional gnome-cards-data theme support.
  final String cardTheme;
  final String? extractedThemePath;

  const Settings({
    this.drawMode = DrawMode.one,
    this.soundEnabled = true,
    this.cardScale = 1.0,
    this.cardTheme = 'default',
    this.extractedThemePath,
  });

  /// Returns a copy of [Settings] with the provided fields replaced.
  Settings copyWith({
    DrawMode? drawMode,
    bool? soundEnabled,
    double? cardScale,
    String? cardTheme,
    Object? extractedThemePath = _sentinel,
  }) =>
      Settings(
        drawMode: drawMode ?? this.drawMode,
        soundEnabled: soundEnabled ?? this.soundEnabled,
        cardScale: cardScale ?? this.cardScale,
        cardTheme: cardTheme ?? this.cardTheme,
        extractedThemePath: extractedThemePath == _sentinel
            ? this.extractedThemePath
            : (extractedThemePath as String?),
      );
}

const _sentinel = Object();

/// Manages loading and persisting user preferences in [LocalStore].
class SettingsController extends StateNotifier<Settings> {
  final LocalStore _store;
  final ThemeExtractor _extractTheme;

  static const _drawModeKey = 'settings.draw_mode';
  static const _soundKey = 'settings.sound_enabled';
  static const _cardScaleKey = 'settings.card_scale';
  static const _cardThemeKey = 'settings.card_theme';

  /// Creates a [SettingsController] backed by [_store] and an optional custom
  /// [extractTheme] resolver (defaulting to [GnomeCardThemeService.ensureThemeExtracted]).
  SettingsController(
    this._store, {
    ThemeExtractor? extractTheme,
  })  : _extractTheme = extractTheme ?? GnomeCardThemeService.ensureThemeExtracted,
        super(const Settings()) {
    _load();
  }

  /// Loads persisted settings from [LocalStore] and validates any saved custom card theme.
  Future<void> _load() async {
    final drawModeName = await _store.getString(_drawModeKey);
    final soundEnabled = await _store.getBool(_soundKey);
    final cardScale = await _store.getDouble(_cardScaleKey);
    var cardTheme = await _store.getString(_cardThemeKey) ?? 'default';

    String? themePath;
    if (cardTheme != 'default') {
      themePath = await _extractTheme(cardTheme);
      if (themePath == null) {
        TalonLogger.warn(
          'Saved card theme "$cardTheme" could not be loaded on startup; reverting to default.',
        );
        cardTheme = 'default';
      }
    }

    state = Settings(
      drawMode: drawModeName == 'three' ? DrawMode.three : DrawMode.one,
      soundEnabled: soundEnabled ?? true,
      cardScale: cardScale != null ? cardScale.clamp(0.25, 1.5) : 1.0,
      cardTheme: cardTheme,
      extractedThemePath: themePath,
    );
  }

  /// Clears Talon's in-memory provider cache and Flutter's image cache so newly
  /// selected card-face textures render immediately.
  void _evictImageCaches() {
    CardAssets.clearCache();
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  }

  /// Sets the draw mode (Draw 1 or Draw 3 cards).
  Future<void> setDrawMode(DrawMode mode) async {
    state = state.copyWith(drawMode: mode);
    await _store.setString(_drawModeKey, mode == DrawMode.three ? 'three' : 'one');
  }

  /// Enables or disables game audio effects.
  Future<void> setSoundEnabled(bool enabled) async {
    state = state.copyWith(soundEnabled: enabled);
    await _store.setBool(_soundKey, enabled);
  }

  /// Sets and persists the card scaling factor (clamped between 0.25 and 1.5).
  // Change Comment: Lowered minimum cardScale clamp to 0.25 (25%) so cards fit comfortably on laptop displays.
  Future<void> setCardScale(double scale) async {
    final clampedScale = double.parse(scale.clamp(0.25, 1.5).toStringAsFixed(2));
    state = state.copyWith(cardScale: clampedScale);
    await _store.setDouble(_cardScaleKey, clampedScale);
  }

  /// Sets the active card deck theme (e.g. `'default'`, `'clubkarte'`, `'adler'`).
  ///
  /// Returns `true` when the card face theme was switched and persisted, or `false`
  /// if extraction failed (in which case the previously active theme is preserved).
  Future<bool> setCardTheme(String themeName) async {
    if (themeName == 'default') {
      _evictImageCaches();
      state = state.copyWith(cardTheme: 'default', extractedThemePath: null);
      await _store.setString(_cardThemeKey, 'default');
      TalonLogger.info('Switched card deck theme to default PNG theme.');
      return true;
    }

    final themePath = await _extractTheme(themeName);
    if (themePath == null || themePath.isEmpty) {
      TalonLogger.error(
        'Card theme switch to "$themeName" failed; preserving active theme "${state.cardTheme}".',
      );
      return false;
    }

    _evictImageCaches();
    state = state.copyWith(cardTheme: themeName, extractedThemePath: themePath);
    await _store.setString(_cardThemeKey, themeName);
    TalonLogger.info('Switched card deck theme to "$themeName" ($themePath).');
    return true;
  }
}

final localStoreProvider = Provider<LocalStore>((ref) => LocalStore());

final settingsControllerProvider = StateNotifierProvider<SettingsController, Settings>(
  (ref) => SettingsController(ref.watch(localStoreProvider)),
);
