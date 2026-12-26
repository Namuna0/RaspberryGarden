import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/services/music_player.dart';
import 'package:raspberry_garden/services/title_music.dart';

/// 呼ばれたことを覚えるだけの、音の出ないもの。
class FakePlayer implements MusicPlayer {
  FakePlayer({this.blocked = 0, this.broken = false});

  /// あと何回、触るまで音を止めるか。
  int blocked;
  final bool broken;
  final calls = <String>[];
  double volume = TitleMusic.volume;

  @override
  Future<bool> play() async {
    calls.add('play');
    if (broken) throw StateError('音を出せない');
    return blocked-- <= 0;
  }

  @override
  Future<void> pause() async => calls.add('pause');

  @override
  Future<void> setVolume(double value) async => volume = value;

  @override
  Future<void> dispose() async => calls.add('dispose');
}

void main() {
  testWidgets('流し始め、だんだん小さくして止める', (tester) async {
    final player = FakePlayer();
    final music = TitleMusic(player: player)..start();
    await tester.pump();
    expect(player.calls, ['play']);
    expect(music.needsTouch.value, isFalse);
    expect(music.startByTouch(), isFalse);

    music.fadeOut();
    await tester.pump(TitleMusic.fade ~/ 2);
    expect(player.volume, inExclusiveRange(.2, .5));
    // 画面を閉じても、小さくしている途中では切らない
    music.close();
    expect(player.calls, ['play']);
    await tester.pump(TitleMusic.fade);
    expect(player.calls, ['play', 'dispose']);
  });

  testWidgets('触るまで音を止められたら、待ってから流す。だめでも、待つのは一度だけ', (tester) async {
    final player = FakePlayer(blocked: 2);
    final music = TitleMusic(player: player)..start();
    await tester.pump();
    expect(music.needsTouch.value, isTrue);
    expect(music.startByTouch(), isTrue);
    await tester.pump();
    expect(player.calls, ['play', 'play']);
    expect(music.needsTouch.value, isFalse);
    expect(music.startByTouch(), isFalse);
    music.close();
    expect(player.calls.last, 'dispose');
  });

  testWidgets('アプリが隠れているあいだは止め、戻ったら続きを流す', (tester) async {
    final player = FakePlayer();
    final music = TitleMusic(player: player)..start();
    await tester.pump();
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    expect(player.calls, ['play', 'pause']);
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(player.calls, ['play', 'pause', 'play']);
    music.close();
  });

  testWidgets('音を出せない端末でも、止まらない', (tester) async {
    final music = TitleMusic(player: FakePlayer(broken: true))..start();
    await tester.pump();
    expect(music.needsTouch.value, isFalse);
    music.close();
    expect(tester.takeException(), isNull);
  });
}
