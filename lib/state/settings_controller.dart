import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/klondike_game.dart';
import '../persistence/local_store.dart';

/// Holds application-wide settings state including draw mode, sound preference,
/// and card scale factor.
class Settings {
  final DrawMode drawMode;
  final bool soundEnabled;

  // Change Comment: Added cardScale to allow players on large/high-resolution monitors
  // (such as 43-inch screens) to shrink card size down to 50% or adjust as desired.
  final double cardScale;

  const Settings({
    this.drawMode = DrawMode.one,
    this.soundEnabled = true,
    this.cardScale = 1.0,
  });

  Settings copyWith({DrawMode? drawMode, bool? soundEnabled, double? cardScale}) => Settings(
        drawMode: drawMode ?? this.drawMode,
        soundEnabled: soundEnabled ?? this.soundEnabled,
        cardScale: cardScale ?? this.cardScale,
      );
}

/// Manages loading and persisting user preferences in [LocalStore].
class SettingsController extends StateNotifier<Settings> {
  final LocalStore _store;

  static const _drawModeKey = 'settings.draw_mode';
  static const _soundKey = 'settings.sound_enabled';
  static const _cardScaleKey = 'settings.card_scale';

  SettingsController(this._store) : super(const Settings()) {
    _load();
  }

  Future<void> _load() async {
    final drawModeName = await _store.getString(_drawModeKey);
    final soundEnabled = await _store.getBool(_soundKey);
    final cardScale = await _store.getDouble(_cardScaleKey);
    state = Settings(
      drawMode: drawModeName == 'three' ? DrawMode.three : DrawMode.one,
      soundEnabled: soundEnabled ?? true,
      cardScale: cardScale != null ? cardScale.clamp(0.25, 1.5) : 1.0,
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
  // Change Comment: Lowered minimum cardScale clamp to 0.25 (25%) so cards fit comfortably on laptop displays.
  Future<void> setCardScale(double scale) async {
    final clampedScale = double.parse(scale.clamp(0.25, 1.5).toStringAsFixed(2));
    state = state.copyWith(cardScale: clampedScale);
    await _store.setDouble(_cardScaleKey, clampedScale);
  }
}

final localStoreProvider = Provider<LocalStore>((ref) => LocalStore());

final settingsControllerProvider = StateNotifierProvider<SettingsController, Settings>(
  (ref) => SettingsController(ref.watch(localStoreProvider)),
);
