import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/klondike_game.dart';
import '../persistence/local_store.dart';
import '../services/gnome_theme_service.dart';

/// Holds application-wide settings state including draw mode, sound preference,
/// card scale factor, and card theme.
class Settings {
  final DrawMode drawMode;
  final bool soundEnabled;
  final double cardScale;
  final String cardTheme;

  const Settings({
    this.drawMode = DrawMode.one,
    this.soundEnabled = true,
    this.cardScale = 1.0,
    this.cardTheme = 'default',
  });

  Settings copyWith({
    DrawMode? drawMode,
    bool? soundEnabled,
    double? cardScale,
    String? cardTheme,
  }) =>
      Settings(
        drawMode: drawMode ?? this.drawMode,
        soundEnabled: soundEnabled ?? this.soundEnabled,
        cardScale: cardScale ?? this.cardScale,
        cardTheme: cardTheme ?? this.cardTheme,
      );
}

/// Manages loading and persisting user preferences in [LocalStore].
class SettingsController extends StateNotifier<Settings> {
  final LocalStore _store;

  static const _drawModeKey = 'settings.draw_mode';
  static const _soundKey = 'settings.sound_enabled';
  static const _cardScaleKey = 'settings.card_scale';
  static const _cardThemeKey = 'settings.card_theme';

  SettingsController(this._store) : super(const Settings()) {
    _load();
  }

  Future<void> _load() async {
    final drawModeName = await _store.getString(_drawModeKey);
    final soundEnabled = await _store.getBool(_soundKey);
    final cardScale = await _store.getDouble(_cardScaleKey);
    var cardTheme = await _store.getString(_cardThemeKey) ?? 'default';
    if (cardTheme == 'ornamental') {
      cardTheme = 'default';
    }
    state = Settings(
      drawMode: drawModeName == 'three' ? DrawMode.three : DrawMode.one,
      soundEnabled: soundEnabled ?? true,
      cardScale: cardScale != null ? cardScale.clamp(0.25, 1.5) : 1.0,
      cardTheme: cardTheme,
    );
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
  Future<void> setCardScale(double scale) async {
    final clampedScale = double.parse(scale.clamp(0.25, 1.5).toStringAsFixed(2));
    state = state.copyWith(cardScale: clampedScale);
    await _store.setDouble(_cardScaleKey, clampedScale);
  }

  /// Sets and persists the card theme (e.g. 'default' or 'anglo_poker').
  Future<void> setCardTheme(String themeKey) async {
    state = state.copyWith(cardTheme: themeKey);
    await _store.setString(_cardThemeKey, themeKey);
    if (themeKey != 'default') {
      final success = await GnomeThemeService.ensureThemeExtracted(themeKey);
      if (success) {
        state = state.copyWith(cardTheme: themeKey);
      }
    }
  }
}

final localStoreProvider = Provider<LocalStore>((ref) => LocalStore());

final settingsControllerProvider = StateNotifierProvider<SettingsController, Settings>(
  (ref) => SettingsController(ref.watch(localStoreProvider)),
);

