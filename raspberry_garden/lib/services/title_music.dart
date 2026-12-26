import 'dart:async';

import 'package:flutter/widgets.dart';

import 'music_player.dart';

/// タイトル画面の曲。開いているあいだ繰り返し流し、本編へ進むときに小さくして消す。
/// 流せなくても、画面はそのまま使える。
class TitleMusic with WidgetsBindingObserver {
  TitleMusic({MusicPlayer? player})
    : _player = player ?? createMusicPlayer(asset, volume);

  /// 曲の終わりの長い無音は切ってある（すぐ頭へ戻って繰り返すように）。
  static const asset = 'assets/audio/awake.mp3';
  static const volume = .7;

  /// 本編へ進むとき、音が消えるまで。
  static const fade = Duration(milliseconds: 1200);
  static const _fadeSteps = 24;

  final MusicPlayer _player;

  /// ブラウザに音を止められていて、画面を触ってもらうのを待っているか。
  final needsTouch = ValueNotifier<bool>(false);

  bool _playing = false;
  bool _hidden = false;
  bool _touched = false;
  bool _ended = false;

  /// 流し始める。
  void start() {
    WidgetsBinding.instance.addObserver(this);
    unawaited(_play());
  }

  /// 音を止められて待っていたら、触った今、流し直して true を返す。
  /// （ブラウザは、触ったその処理の中で流したときだけ音を出させる）
  bool startByTouch() {
    if (!needsTouch.value) return false;
    // それでも流せないときに、何度も触らせない
    _touched = true;
    needsTouch.value = false;
    unawaited(_play());
    return true;
  }

  Future<void> _play() async {
    try {
      final playing = await _player.play();
      if (_ended) return;
      _playing = playing;
      needsTouch.value = !playing && !_touched;
      if (playing && _hidden) await _player.pause();
    } catch (e) {
      debugPrint('title music error: $e');
    }
  }

  /// だんだん小さくして止める（画面が替わっても、消えるまで続く）。
  void fadeOut() {
    if (_ended) return;
    _end();
    var left = _fadeSteps;
    Timer.periodic(fade ~/ _fadeSteps, (timer) {
      left--;
      if (left > 0) {
        _quietly(_player.setVolume(volume * left / _fadeSteps));
        return;
      }
      timer.cancel();
      _quietly(_player.dispose());
    });
  }

  /// すぐに止める。[fadeOut] のあとなら、何もしない。
  void close() {
    if (_ended) return;
    _end();
    _quietly(_player.dispose());
  }

  void _end() {
    _ended = true;
    WidgetsBinding.instance.removeObserver(this);
  }

  /// アプリやタブが隠れているあいだは止める。
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden ||
          AppLifecycleState.paused ||
          AppLifecycleState.detached:
        if (_hidden) return;
        _hidden = true;
        if (_playing) _quietly(_player.pause());
      case AppLifecycleState.resumed:
        if (!_hidden) return;
        _hidden = false;
        if (_playing) unawaited(_play());
      case AppLifecycleState.inactive:
        break;
    }
  }

  void _quietly(Future<void> work) => unawaited(
    work.catchError((Object e) => debugPrint('title music error: $e')),
  );
}
