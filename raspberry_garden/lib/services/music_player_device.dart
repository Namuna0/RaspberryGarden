import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'music_player.dart';

/// スマホ・PC のアプリで、[asset] の曲を [volume] の大きさで流すもの。
MusicPlayer createMusicPlayer(String asset, double volume) =>
    _DeviceMusicPlayer(asset, volume);

class _DeviceMusicPlayer implements MusicPlayer {
  _DeviceMusicPlayer(this._asset, this._volume);

  final String _asset;
  final double _volume;

  // アセットの場所は、ほかの絵などと同じく assets/ から書く
  final _player = AudioPlayer()..audioCache = AudioCache(prefix: '');
  bool _loaded = false;

  @override
  Future<bool> play() async {
    if (_loaded) {
      await _player.resume();
      return true;
    }
    // iPhone では、消音のスイッチに従い、ほかのアプリの音楽も止めない
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      await _player.setAudioContext(
        AudioContext(
          iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
        ),
      );
    }
    await _player.setReleaseMode(ReleaseMode.loop);
    await _player.play(AssetSource(_asset), volume: _volume);
    _loaded = true;
    return true;
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> setVolume(double volume) => _player.setVolume(volume);

  @override
  Future<void> dispose() => _player.dispose();
}
