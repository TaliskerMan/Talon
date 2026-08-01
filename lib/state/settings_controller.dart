import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/klondike_game.dart';
import '../persistence/local_store.dart';

class Settings {
  final DrawMode drawMode;
  final bool soundEnabled;

  const Settings({this.drawMode = DrawMode.one, this.soundEnabled = true});

  Settings copyWith({DrawMode? drawMode, bool? soundEnabled}) => Settings(
        drawMode: drawMode ?? this.drawMode,
        soundEnabled: soundEnabled ?? this.soundEnabled,
      );
}

class SettingsController extends StateNotifier<Settings> {
  final LocalStore _store;

  static const _drawModeKey = 'settings.draw_mode';
  static const _soundKey = 'settings.sound_enabled';

  SettingsController(this._store) : super(const Settings()) {
    _load();
  }

  Future<void> _load() async {
    final drawModeName = await _store.getString(_drawModeKey);
    final soundEnabled = await _store.getBool(_soundKey);
    state = Settings(
      drawMode: drawModeName == 'three' ? DrawMode.three : DrawMode.one,
      soundEnabled: soundEnabled ?? true,
    );
  }

  Future<void> setDrawMode(DrawMode mode) async {
    state = state.copyWith(drawMode: mode);
    await _store.setString(_drawModeKey, mode == DrawMode.three ? 'three' : 'one');
  }

  Future<void> setSoundEnabled(bool enabled) async {
    state = state.copyWith(soundEnabled: enabled);
    await _store.setBool(_soundKey, enabled);
  }
}

final localStoreProvider = Provider<LocalStore>((ref) => LocalStore());

final settingsControllerProvider = StateNotifierProvider<SettingsController, Settings>(
  (ref) => SettingsController(ref.watch(localStoreProvider)),
);
