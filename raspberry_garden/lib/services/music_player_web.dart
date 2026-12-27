import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:web/web.dart' as web;

import 'music_player.dart';

/// ブラウザで、[asset] の曲を [volume] の大きさで流すもの。
MusicPlayer createMusicPlayer(String asset, double volume) =>
    _WebMusicPlayer(asset, volume);

class _WebMusicPlayer implements MusicPlayer {
  _WebMusicPlayer(String asset, double volume)
    : _audio = web.HTMLAudioElement()
        ..src = ui_web.assetManager.getAssetUrl(asset)
        ..loop = true
        ..volume = volume;

  final web.HTMLAudioElement _audio;

  @override
  Future<bool> play() async {
    try {
      await _audio.play().toDart;
      return true;
    } catch (e) {
      // 画面を触るまで音を出させない、ブラウザの決まりで止められた
      if ('$e'.contains('NotAllowedError')) return false;
      rethrow;
    }
  }

  @override
  Future<void> pause() async => _audio.pause();

  // iPhone のブラウザでは変えられない（書き込んでも無視される）
  @override
  Future<void> setVolume(double volume) async => _audio.volume = volume;

  @override
  Future<void> dispose() async {
    _audio.pause();
    // 読み込みもやめて、メモリを返す
    _audio.removeAttribute('src');
    _audio.load();
  }
}
