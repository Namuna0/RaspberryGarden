export 'music_player_device.dart'
    if (dart.library.js_interop) 'music_player_web.dart';

/// 1つの曲を繰り返し流すもの。スマホ・PC のアプリとブラウザで中身が違う（createMusicPlayer で作る）。
abstract interface class MusicPlayer {
  /// 流し始める（止めていたら、続きから）。
  /// ブラウザが、画面を触るまで音を止めているときは false。
  Future<bool> play();

  /// いったん止める。
  Future<void> pause();

  /// 音の大きさ（0 から 1）。
  Future<void> setVolume(double volume);

  /// 止めて片付ける。
  Future<void> dispose();
}
