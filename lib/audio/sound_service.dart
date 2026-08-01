import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Best-effort sound effects, ported from aisleriot's data/sounds/*.ogg.
/// Playback failures are swallowed — sound is a non-critical enhancement,
/// never something that should crash or block a move.
class SoundService {
  final AudioPlayer _player = AudioPlayer();

  Future<void> _play(String asset) async {
    try {
      await _player.play(AssetSource(asset));
    } catch (_) {
      // ignored
    }
  }

  Future<void> slide() => _play('sounds/slide.ogg');
  Future<void> victory() => _play('sounds/victory.ogg');
}

final soundServiceProvider = Provider<SoundService>((ref) => SoundService());
