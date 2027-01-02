import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../api/adventure_api.dart';
import '../api/api_client.dart';
import '../api/battle_api.dart';
import '../models/battle_status.dart';
import '../models/pending_gain.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/battle/battle_controls.dart';
import '../widgets/battle/battle_cut_in.dart';
import '../widgets/battle/battle_events.dart';
import '../widgets/battle/battle_field.dart';
import '../widgets/battle/battle_floats.dart';
import '../widgets/battle/battle_injury_card.dart';
import '../widgets/battle/battle_log_sheet.dart';
import '../widgets/battle/battle_phase_bar.dart';
import '../widgets/battle/battle_prompt_sheet.dart';
import '../widgets/battle/battle_result_card.dart';
import '../widgets/battle/battle_run_scene.dart';
import '../widgets/battle/battle_start_card.dart';
import '../widgets/battle/gain_filing.dart';
import '../widgets/battle/local_prompt.dart';
import '../widgets/garden_page.dart';
import '../widgets/page_header.dart';

/// バトル画面。戦闘の開始から進行まで、ボタンと名前の選択で操作する（チャットに書かない）。
/// 戦場に味方とエネミーを並べ、スキルの発動と成否・接近はキャラクターの上に、遭遇・進行・ドロップは戦場の上に出す。
/// 操作（スキルの宣言・対象選択・装備選択・実行処理・結果の確認など）は、すべて窓（ポップアップ）で出す。
/// 実行処理を押すと窓を閉じて演出を見せ、次の案内があれば処理のあと開き直す。処理中の印は戦場の上の帯に出す。
/// 下の欄は「操作」と「ログ」だけなので、案内が出ても戦場の並びは動かない。
/// チャットの記録は補助の機能で、「ログ」を押したときだけ開く。
class BattlePage extends StatefulWidget {
  const BattlePage({
    super.key,
    required this.session,
    this.active = true,
    this.onOpenMenu,
    this.onOpenAdventure,
    this.embedded = false,
    this.onFinished,
    this.run,
    this.runGains = const [],
    this.onReady,
  });

  /// 戦況を初めて読み終えたとき（冒険の画面が、入れ替えの演出を開く）。
  final VoidCallback? onReady;

  final AppSession session;

  /// 冒険の画面の中で出しているか（冒険の宣言から始まった戦闘）。
  /// そのときは見出しを「冒険」にし、戦闘が終わって閉じたら [onFinished] で冒険の画面に戻す（探索を始める欄は出さない）。
  final bool embedded;

  /// 冒険の画面の中で出しているとき、戦闘が終わって冒険の画面に戻すとき。
  final VoidCallback? onFinished;

  /// 遭遇せずに終わった進行ロール。あれば、戦況は読まずに、これを1回ずつ見せて結果を出す（閉じたら [onFinished]）。
  final BattleRun? run;

  /// そのときの、記録待ちの入手。
  final List<PendingGain> runGains;

  /// 冒険の画面を開く（戦闘が終わって、探索の続きを進めるとき）。
  final VoidCallback? onOpenAdventure;

  /// 表示中で、アプリが前に出ているか。隠れている間は読み直さない（通信と電池を使わない）。
  final bool active;

  /// 見出しのメニューボタンで、横のメニューを開く。
  final VoidCallback? onOpenMenu;

  @override
  State<BattlePage> createState() => _BattlePageState();
}

/// 操作の窓に出す中身（案内と見出し）。
class _Shown {
  const _Shown(this.prompt, this.title, {this.busy = false, this.readOnly = false});

  final BattlePrompt prompt;
  final String title;

  /// 操作を送って処理中（窓の中の操作は押せず、「処理中」を出す）。
  final bool busy;

  /// ほかの人宛ての案内（見るだけ。押せない）。
  final bool readOnly;
}

class _BattlePageState extends State<BattlePage>
    with PromptSheetHost, GainFiling {
  static const _interval = Duration(seconds: 2);

  /// 数字の演出（battle_unit.dart の _FloatText、1.8 秒）が終わるまで残す。
  static const _floatDuration = Duration(milliseconds: 2000);

  /// キャラクターの上の出来事と、戦場の上の知らせが消えるまで。
  static const _calloutDuration = Duration(milliseconds: 1800);
  static const _noteDuration = Duration(milliseconds: 2800);

  /// 操作を送った直後と、少し後にもう一度読む（Bot の返事が遅れるため）。
  static const _afterSendDelay = Duration(milliseconds: 250);

  /// 演出の前に操作の窓を閉じるときの、閉じ終わるまでの待ち（窓の下に演出が隠れないように）。
  static const _sheetCloseDelay = Duration(milliseconds: 300);

  /// 同時に届いた行動を順に出すときの、行動と行動の間。
  static const _stepGap = Duration(milliseconds: 1600);

  /// 発動ロールのある行動で、受けたダメージを出すまでの待ち（サイコロが止まって、少し後）。
  static const _afterRoll = Duration(milliseconds: 900);
  static const _settleDelay = Duration(milliseconds: 1500);

  /// 受けたダメージを見せてから、重症ロールの結果の窓を出すまでの待ち。
  static const _injuryDelay = Duration(milliseconds: 1200);

  /// 操作を送ったあと、Bot の返事（案内の変化）を待つ上限。過ぎたら、同じ案内でももう一度押せる。
  static const _answerWait = Duration(seconds: 8);

  /// 戦況の読み書き。冒険の画面の中では、自分が参加している戦闘だけを扱う。
  BattleApi get _battle =>
      widget.embedded ? widget.session.battle.inAdventure : widget.session.battle;

  final _floatTracker = BattleFloatTracker();
  final _eventTracker = BattleEventTracker();

  Timer? _timer;
  Timer? _playTimer;

  /// 演出を出す・消すまでの待ち（画面を閉じたら止める）。
  final List<({DateTime due, VoidCallback action, Timer timer})> _stepTimers =
      [];

  /// 少し後に行う。画面を閉じたときに止められるよう、待ちを覚えておく。
  void _later(Duration delay, VoidCallback action) {
    // 重症ロールの結果を読んでもらうあいだに決まった演出も、閉じてから始める
    if (_paused case final paused?) {
      paused.add((left: delay, action: action));
      return;
    }
    _stepTimers.removeWhere((t) => !t.timer.isActive);
    _stepTimers.add((
      due: DateTime.now().add(delay),
      action: action,
      timer: Timer(delay, action),
    ));
  }

  /// いま戦場の上に出している開始アニメ（戦闘開始・フェーズ・行動順・ターン・戦闘終了）。
  BattleCallout? _cutIn;

  /// 最後に見せた開始アニメ（続きを見せているあいだ、上の帯もここに合わせる）。すべて見せ終えたら null。
  BattleCutIn? _playedCutIn;

  /// 行動の演出のあとに開始アニメが続くとき、最初のアニメを出すまで上の帯に出しておく前の戦況。
  BattleStatus? _heldBar;

  /// 届いた開始アニメと行動を、すべて見せ始め終える時刻。このあとに届いた出来事は、これより後に見せる。
  DateTime _queueEnd = DateTime.fromMillisecondsSinceEpoch(0);

  /// 重症ロールの結果を読んでもらうあいだ、止めている演出（残りの待ちと、することの組）と、止めた時刻。
  List<({Duration left, VoidCallback action})>? _paused;
  DateTime _pausedAt = DateTime.fromMillisecondsSinceEpoch(0);
  Completer<void>? _resumed;

  /// 重症ロールの結果を窓で出し、閉じるまで、後に続く演出（戦闘終了のアニメなど）を止める。
  void _showInjuries(List<BattleEvent> injuries) {
    if (!mounted) return;
    setState(() => _injuries.addAll(injuries));
    if (_paused != null) return;
    final now = DateTime.now();
    final waiting = _stepTimers.where((t) => t.timer.isActive).toList()
      ..sort((a, b) => a.due.compareTo(b.due));
    for (final t in waiting) {
      t.timer.cancel();
    }
    _stepTimers.clear();
    _playTimer?.cancel();
    _pausedAt = now;
    _paused = [
      for (final t in waiting) (left: t.due.difference(now), action: t.action),
    ];
    _resumed = Completer<void>();
  }

  /// 止めていた演出を、止めたところから続ける。
  void _resumePlayback() {
    final paused = _paused;
    if (paused == null) return;
    final stopped = DateTime.now().difference(_pausedAt);
    _paused = null;
    _queueEnd = _queueEnd.add(stopped);
    _playingUntil = _playingUntil.add(stopped);
    for (final t in paused) {
      _later(t.left.isNegative ? Duration.zero : t.left, t.action);
    }
    _startPlayTimer();
    _resumed?.complete();
    _resumed = null;
  }
  bool _refreshing = false;
  BattleStatus _status = BattleStatus.none;

  /// 戦況を一度でも読めたか（読む前の空の戦況で、戦闘が終わったと思わないため）。
  bool _loaded = false;

  /// 冒険の画面に戻すことを決めた（何度も戻さない）。
  bool _finishing = false;

  /// 冒険の画面の中で出しているとき、戦闘が終わって、結果の窓などを見せ終えたら冒険の画面に戻す。
  void _finishIfDone() {
    if (!widget.embedded || _finishing || !_loaded) return;
    if (_status.inCombat || _status.finished || _report != null) return;
    if (_processing || localPrompt != null || filingGains) return;
    if (_injuries.isNotEmpty) return;
    _finishing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onFinished?.call();
    });
  }
  String? _error;

  /// 戦闘を終えたあとの記録（全滅ロールの結果など）。窓ではなく、戦場の中に出して読んでもらう。
  ({String title, String text})? _report;

  /// 最後に見ていた戦場のエリア（戦闘を閉じたあとも、同じ絵の上に記録を出すため）。
  String _area = '';

  /// この結果の画面で、入手を記録した内容と、もう記録先を聞いた記録待ちの入手（「あとで記録する」）。
  final List<String> _filed = [];
  String _askedGains = '';

  /// 案内も自分の番も来ないまま、しばらく経った（「処理を再開」を出す）。
  bool _stuck = false;
  Timer? _stuckTimer;
  static const _stuckAfter = Duration(seconds: 8);

  final List<BattleFloat> _floats = [];
  final List<BattleCallout> _callouts = [];
  final List<BattleCallout> _notes = [];

  /// 窓で出している重症ロールの結果（閉じるまで残す）と、出すことを決めたところまでの出来事の番号。
  final List<BattleEvent> _injuries = [];
  int _injurySeq = 0;

  /// 途中から見始めた（画面を開いた・表示に戻った）後の、最初の読み直しか。
  bool _catchingUp = true;

  /// サイコロが転がっている間（止まると完了する）。この間に届いた結果は、止まってから見せる。
  Completer<void>? _diceDone;
  int _diceToken = 0;

  /// 結果を見せるまでの間、戦場に出しておく前のキャラクター（前の HP のまま見せる）。
  List<BattleActor>? _heldActors;
  int _heldToken = 0;

  /// サイコロを転がし始めた。止まるまで（_afterRoll の間）、次の結果を待たせる。
  void _holdDice() {
    final done = _diceDone ?? Completer<void>();
    _diceDone = done;
    final token = ++_diceToken;
    _later(_afterRoll, () {
      if (token != _diceToken) return;
      _diceDone = null;
      if (!done.isCompleted) done.complete();
    });
  }

  /// キャラクターごとの最後の発動ロール。カウンターを選んでいる間は、起点の行動をした人の達成値を残す。
  final Map<String, BattleCallout> _lastRolls = {};

  /// カウンターを選んでいる間に見せる、起点の行動の達成値。
  /// Bot が今の値を送ってくれば、それを使う（覚えていたロールが前の行動のものでも、ずれない）。
  BattleCallout? _counterRootRoll() {
    final id = _status.counterRoot;
    if (id.isEmpty) return null;
    final kept = _lastRolls[id];
    final now = _status.counterRoll;
    if (now == null) return kept;
    // 覚えていたロールと同じなら、そのまま（サイコロを転がし直さない）
    if (kept != null && kept.roll == now.roll && kept.rollTarget == now.target) {
      return kept;
    }
    // 今のロールの演出がまだ再生されていない（これから出る）間は、前の値を出さずに待つ
    if (_playTimer?.isActive ?? false) return null;
    return BattleCallout(
      id: -1 - now.roll.round() * 1000 - now.target.round(),
      text: '',
      tone: switch (now.ok) {
        true => BattleTone.success,
        false => BattleTone.failure,
        null => BattleTone.neutral,
      },
      actorId: id,
      roll: now.roll,
      rollTarget: now.target,
    );
  }

  /// 出来事の演出（数字・知らせ）が再生し終わる時刻。これより前は、新しい案内の窓を出さない。
  DateTime _playingUntil = DateTime.fromMillisecondsSinceEpoch(0);

  /// 自動で開いた窓の案内の鍵。窓を閉じたあと、同じ案内のままなら開き直さない（もう一度は下の宣言のボタンから）。
  /// 宣言できない間（演出・処理中・ほかの人の番）をはさんだら null に戻し、また宣言できるようになったときに開く。
  String? _shownKey;

  /// 操作の窓の中身（案内が変わると差し替える）。
  final ValueNotifier<_Shown?> _sheet = ValueNotifier<_Shown?>(null);

  /// 操作を送っているあいだ（送信と、その後の読み直しの間）。
  bool _sending = false;

  /// 操作を送ったときの案内の鍵と時刻。同じ案内が残っているあいだは処理中として、二重に送らせない。
  String? _answeredKey;
  DateTime _answeredAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// Bot が処理中（戦闘の状態が busy）のあいだ。
  bool _serverBusy = false;

  /// 宣言の入力を手元で集めているあいだ（スキル・対象などの窓を出している）。このあいだは案内の窓を自動で開かない。
  bool _declaring = false;

  @override
  void initState() {
    super.initState();
    if (widget.run != null) {
      // 遭遇しなかった進行ロールは、読むものが無いのですぐに見せる
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onReady?.call();
      });
      return;
    }
    if (widget.active) _refresh();
    _timer = Timer.periodic(_interval, (_) {
      if (widget.active) _refresh();
    });
  }

  @override
  void didUpdateWidget(covariant BattlePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 表示に戻ったら、すぐ読み直す。隠れていた間の出来事はまとめて再生せず、今の状態から見せる。
    if (widget.run == null && widget.active && !oldWidget.active) {
      _eventTracker.reset();
      _floatTracker.reset();
      _catchingUp = true;
      _refresh();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _stuckTimer?.cancel();
    _playTimer?.cancel();
    for (final t in _stepTimers) {
      t.timer.cancel();
    }
    // 待っている読み直しを終わらせる（画面を閉じた後は何もしない）
    if (_diceDone case final done? when !done.isCompleted) done.complete();
    _resumed?.complete();
    _sheet.dispose();
    super.dispose();
  }

  /// 戦況を読む。HP が変わった人には数字を出し、新しい出来事を画面に出して、少しして消す。
  /// [fresh] なら、読んでいる途中のもの（操作を送る前に読み始めたもの）が終わってから、もう一度読む。
  Future<void> _refresh({bool fresh = false}) async {
    if (widget.run != null) return;
    if (_refreshing) {
      if (!fresh) return;
      while (_refreshing && mounted) {
        await Future<void>.delayed(const Duration(milliseconds: 30));
      }
      if (!mounted) return;
    }
    _refreshing = true;
    try {
      final status = await _battle.status(
        me: widget.session.userId,
      );
      if (!mounted) return;
      // 戦闘の処理中は、前の画面のまま次の読み直しを待つ（空の画面に戻さない）。操作は押せないよう「処理中」を出す。
      if (status.busy) {
        if (!_serverBusy) setState(() => _serverBusy = true);
        return;
      }

      final fresh = _eventTracker.update(
        status,
        gathered: _status.gathering,
        progress: _freshProgress(status),
      );
      final injuries = _freshInjuries(status);
      // 次の戦闘が始まった：前の戦闘のエネミーと同じ名前でも、HP の差を数字に出さない
      final opens = fresh.any((c) => c.cutIn?.kind == BattleCutInKind.opening);
      if (opens) _floatTracker.reset();
      // 攻撃で受けたダメージは、行動ごとの演出（数字が転がって決まる）で出す。HP の差の数字は重ねない
      //（HP の消費も、消費の演出で出す）。
      final damaged = {
        for (final c in fresh)
          if (c.amount != null || c.costs.containsKey('HP')) c.actorId,
      };
      final floats = _floatTracker
          .update(status)
          .where((f) => f.heal || !damaged.contains(f.actorId))
          .toList();
      // 演出があるときに窓が開いていたら、先に窓を閉じてから再生する（敵の行動などが窓に隠れないように）。
      // 閉じ終わるまでは画面を前のままにして、演出と数字の変化を一緒に見せる。
      if ((floats.isNotEmpty || fresh.isNotEmpty || injuries.isNotEmpty) &&
          sheetOpen &&
          localPrompt == null) {
        _closeSheetForPlayback();
        await Future<void>.delayed(_sheetCloseDelay);
        if (!mounted) return;
      }
      // 前の行動のサイコロがまだ転がっているときは、止まるまで待ってから見せる
      //（サイコロの途中で、ダメージや回復の数字・HP の変化を出さない）。
      if ((floats.isNotEmpty || fresh.isNotEmpty || injuries.isNotEmpty) &&
          _diceDone != null) {
        await _diceDone!.future;
        if (!mounted) return;
      }
      // 重症ロールの結果を読んでいるあいだは、閉じるまで待ってから続きを見せる
      if (fresh.isNotEmpty || floats.isNotEmpty) {
        while (_resumed != null) {
          await _resumed!.future;
          if (!mounted) return;
        }
      }
      // 前に届いた開始アニメの途中なら、それを見せ終えてから続ける
      final behind = _queueEnd.difference(DateTime.now());
      final base = fresh.isEmpty || behind.isNegative ? Duration.zero : behind;
      final delays = [
        for (final d in playbackDelays(
          fresh,
          stepGap: _stepGap,
          afterRoll: _afterRoll,
        ))
          base + d,
      ];
      for (final (i, c) in fresh.indexed) {
        // 次に届く出来事は、開始アニメとサイコロが終わってから見せる
        final until = DateTime.now().add(
          delays[i] +
              (c.cutIn?.duration ?? (c.roll != null ? _afterRoll : Duration.zero)),
        );
        if (until.isAfter(_queueEnd)) _queueEnd = until;
      }
      // ダメージ・回復の数字と HP の変化は、この行動のサイコロが止まってから見せる
      final resultAt =
          base +
          resultDelay(fresh, stepGap: _stepGap, afterRoll: _afterRoll);
      _holdForPlayback(
        hasFloats: floats.isNotEmpty,
        fresh: fresh,
        delays: delays,
        floatDelay: resultAt,
      );
      // 開始アニメの中で次の戦闘が始まるときは、前の戦闘の並びは残さず、これから見せるダメージを受ける前の姿にする
      //（参加者を集めるところを見せていたら、その並びがそのまま始まる前の姿）。
      final gathered = _status.gathering && _status.actors.isNotEmpty;
      final previousActors = opens && !gathered
          ? [
              for (final a in _adjusted(status.actors, fresh, 1))
                a.adjusted(const {}, state: '行動前'),
            ]
          : _status.actors;
      setState(() {
        _serverBusy = false;
        // フェーズやターンが変わったことは、開始アニメより先に上の帯へ出さない
        if (_playedCutIn == null &&
            _status.started &&
            fresh.any((c) => c.cutIn != null)) {
          _heldBar ??= _status;
        }
        // 前の戦闘の結果で記録した内容は、次の戦闘には持ち越さない
        if (!status.resultPhase && !(status.finished && _status.finished)) {
          _filed.clear();
          _askedGains = '';
        }
        if (status.area.isNotEmpty) _area = status.area;
        _status = status;
        _watchStuck();
        if (!_loaded) widget.onReady?.call();
        _loaded = true;
        _error = null;
        // 戦闘が終わったら、残しておいた達成値も消す
        if (!status.inCombat || !status.started) _lastRolls.clear();
        if (resultAt == Duration.zero) {
          _floats.addAll(floats);
        } else if (status.inCombat && status.started) {
          if (opens) {
            _heldActors = previousActors;
          } else {
            _heldActors ??= previousActors;
          }
        }
      });
      if (resultAt > Duration.zero) {
        final token = ++_heldToken;
        _later(resultAt, () {
          if (!mounted) return;
          setState(() {
            if (token == _heldToken) _heldActors = null;
            _floats.addAll(floats);
          });
        });
      }
      // 重症ロールの結果は、そのもとになったダメージを見せてから出す。
      // 一緒に見せる演出が無ければすぐに出す（前のアニメの途中なら、見せ終えてから）
      if (injuries.isNotEmpty) {
        final at = fresh.isNotEmpty || floats.isNotEmpty
            ? _nextAfterInjury(injuries.first, fresh, delays) ??
                  resultAt + _injuryDelay
            : behind;
        if (at > Duration.zero) {
          _later(at, () => _showInjuries(injuries));
        } else {
          _showInjuries(injuries);
        }
      }
      // 案内が変わったら、送った案内の鍵を外す（次の案内は、もう一度押せる）。
      if (_answeredKey != null && _shownContent().prompt.key != _answeredKey) _answeredKey = null;
      _syncPrompt();
      for (final f in floats) {
        _later(resultAt + _floatDuration, () {
          if (mounted) setState(() => _floats.removeWhere((x) => x.id == f.id));
        });
      }
      // 同時に届いた複数の行動（敵が続けて宣言したときなど）は、行動ごとに間を空けて順に出す。
      for (final (i, c) in fresh.indexed) {
        final onActor = c.actorId.isNotEmpty;
        void show() {
          if (!mounted) return;
          if (c.cutIn case final cutIn?) {
            _showCutIn(c, cutIn);
            return;
          }
          setState(() {
            // 消費とダメージは、この行動の分だけを、ここでゲージに出す（すべての演出が終わるのを待たない）
            if (_heldActors case final held?) {
              _heldActors = _adjusted(held, [c], -1);
            }
            (onActor ? _callouts : _notes).add(c);
            if (onActor && c.roll != null) _lastRolls[c.actorId] = c;
          });
          if (c.roll != null) _holdDice();
          _later(_showsFor(c), () {
            if (!mounted) return;
            setState(
              () => (onActor ? _callouts : _notes)
                  .removeWhere((x) => x.id == c.id),
            );
          });
        }

        if (delays[i] == Duration.zero && _paused == null) {
          show();
        } else {
          _later(delays[i], show);
        }
      }
    } catch (e) {
      debugPrint('battle refresh error: $e');
      if (mounted) setState(() => _error = '通信できませんでした');
    } finally {
      _refreshing = false;
    }
  }

  /// まだ見せていない進行ロール（前に見せた次の回から、今の戦闘の回まで）。無ければ null。
  BattleCutIn? _freshProgress(BattleStatus status) {
    final session = widget.session;
    final now = status.rolls.where((r) => r.now).firstOrNull;
    if (now == null) {
      // 進行ロールの途中なら、次の戦闘を待つあいだ（戦闘中でない返事が混ざることがある）も覚えておく。
      // 忘れると、次の戦闘の前に、また1回目から見せてしまう
      if (!status.inCombat && !(session.seenProgress?.more ?? false)) {
        session.seenProgress = null;
      }
      return null;
    }
    final table =
        '${status.area}|${[for (final r in status.rolls) r.die].join(',')}';
    final seen = session.seenProgress;
    final from = seen?.table == table ? seen!.step : 0;
    session.seenProgress = (
      table: table,
      step: now.step,
      more: status.rolls.any((r) => r.encounter && r.step > now.step),
    );
    final steps = [
      for (final r in status.rolls)
        if (r.step > from && r.step <= now.step) r,
    ];
    return steps.isEmpty
        ? null
        : BattleCutIn.progress(steps, total: status.rolls.length);
  }

  /// 案内も自分の番も来ないまま止まっていないかを見張る（止まっていたら「処理を再開」を出す）。
  void _watchStuck() {
    final waits =
        _status.inCombat &&
        _status.started &&
        !_status.resultPhase &&
        _status.prompt == null &&
        !_canDeclare;
    if (waits) {
      _stuckTimer ??= Timer(_stuckAfter, () {
        if (mounted) setState(() => _stuck = true);
      });
      return;
    }
    _stuckTimer?.cancel();
    _stuckTimer = null;
    _stuck = false;
  }

  /// 開始アニメを戦場の上に出し、終わったら消す。
  void _showCutIn(BattleCallout callout, BattleCutIn cutIn) {
    setState(() {
      _cutIn = callout;
      _playedCutIn = cutIn;
      _heldBar = null;
    });
    _later(cutIn.duration, () {
      if (!mounted || _cutIn?.id != callout.id) return;
      setState(() => _cutIn = null);
    });
  }

  /// 演出の消費・ダメージ・接近を、キャラクターに出したもの（[sign] が -1）・出す前に戻したもの（1）。
  static List<BattleActor> _adjusted(
    List<BattleActor> actors,
    List<BattleCallout> callouts,
    int sign,
  ) {
    final changes = <String, Map<String, double>>{};
    void add(String id, String name, double amount) {
      final own = changes[id] ??= {};
      own[name] = (own[name] ?? 0) + sign * amount;
    }

    final approached = {
      for (final c in callouts)
        if (c.approach) c.actorId,
    };
    for (final c in callouts) {
      if (c.amount case final amount?) add(c.actorId, 'HP', amount);
      if (c.actGain != 0) add(c.actorId, 'ACT', -c.actGain);
      c.costs.forEach((name, amount) => add(c.actorId, name, amount));
    }
    return [
      for (final a in actors)
        if (changes.containsKey(a.id) || approached.contains(a.id))
          a.adjusted(
            changes[a.id] ?? const {},
            approached: approached.contains(a.id) ? sign < 0 : null,
          )
        else
          a,
    ];
  }

  /// 重症ロールのあとにも行動やアニメが続くとき、それが始まる直前（窓を出して、続きを待たせるところ）。
  /// 戦闘の始まりに振られた結果を、あとの攻撃を見せてから出さないため。続きが無ければ null。
  Duration? _nextAfterInjury(
    BattleEvent injury,
    List<BattleCallout> fresh,
    List<Duration> delays,
  ) {
    final before = _eventTracker.injuryAfter[injury.seq];
    if (before == null) return null;
    final step = before == 0 ? -1 : fresh[before - 1].step;
    final next = [
      for (final (i, c) in fresh.indexed)
        if (c.step > step) delays[i],
    ];
    if (next.isEmpty) return null;
    final at = next.reduce((a, b) => a < b ? a : b);
    return at - const Duration(milliseconds: 20);
  }

  /// まだ窓で出していない重症ロールの結果。
  /// 途中から見始めたときは、見ていない間に振られた自分のキャラクターの分だけを出す（戦闘の始まりに振られることもある）。
  List<BattleEvent> _freshInjuries(BattleStatus status) {
    final latest = status.lastEventSeq;
    if (latest == null) return const [];
    // Bot が再起動して番号が戻ったら、そこから数え直す
    if (latest < _injurySeq) _injurySeq = 0;
    if (latest < widget.session.closedInjurySeq) {
      widget.session.closedInjurySeq = 0;
    }
    final mine = {
      for (final a in status.actors)
        if (a.mine) a.id,
    };
    final seen = math.max(_injurySeq, widget.session.closedInjurySeq);
    final fresh = [
      for (final e in status.events)
        if (e.isInjury && e.seq > seen)
          if (!_catchingUp || mine.contains(e.actorId)) e,
    ];
    _injurySeq = latest;
    _catchingUp = false;
    return fresh;
  }

  /// 重症ロールの結果の窓を閉じる。待たせていた案内や結果は、ここから出す。
  void _closeInjuries() {
    setState(() {
      widget.session.closedInjurySeq = math.max(
        widget.session.closedInjurySeq,
        _injuries.last.seq,
      );
      _injuries.clear();
    });
    _resumePlayback();
    _syncPrompt();
  }

  /// 出来事を出しておく長さ。行動順ロールのダイス目は、チームの平均を出す前に消す。
  static Duration _showsFor(BattleCallout c) => c.dice != null
      ? BattleCutIn.diceShown
      : c.actorId.isEmpty
      ? _noteDuration
      : _calloutDuration;

  /// 出来事を再生しているあいだは、次の案内を出さない。再生が終わったら、そのときに出す。
  void _holdForPlayback({
    required bool hasFloats,
    required List<BattleCallout> fresh,
    required List<Duration> delays,
    Duration floatDelay = Duration.zero,
  }) {
    var longest = hasFloats ? floatDelay + _floatDuration : Duration.zero;
    for (final (i, c) in fresh.indexed) {
      // 後の行動ほど遅れて出るので、その分も待つ
      final d =
          (c.cutIn?.duration ?? _showsFor(c)) + delays[i];
      if (d > longest) longest = d;
    }
    if (longest == Duration.zero) return;
    final until = DateTime.now().add(longest);
    if (until.isAfter(_playingUntil)) _playingUntil = until;
    _startPlayTimer();
  }

  /// 再生が終わる時刻に、画面と案内を出し直す。
  void _startPlayTimer() {
    _playTimer?.cancel();
    _playTimer = Timer(_playingUntil.difference(DateTime.now()), () {
      if (!mounted) return;
      setState(() {
        // 時計の細かなずれで、見せ終えたのに「まだ途中」と数えないようにする
        _playingUntil = DateTime.fromMillisecondsSinceEpoch(0);
        _playedCutIn = null;
        _heldBar = null;
      });
      _syncPrompt();
    });
  }

  /// 再生が終わっているか（重症ロールの結果の窓は、閉じるまで待つ）。
  bool get _settled =>
      _injuries.isEmpty && !DateTime.now().isBefore(_playingUntil);

  /// 操作を送って返事を待っているあいだ（送信中・Bot が処理中・送った案内がまだ同じまま）。
  /// 同じ案内のままでも、送ってから上限の時間が過ぎたら、もう一度押せるようにする。
  bool get _processing {
    if (_sending || _serverBusy) return true;
    final key = _answeredKey;
    return key != null &&
        _shownContent().prompt.key == key &&
        DateTime.now().difference(_answeredAt) < _answerWait;
  }

  /// Bot が今求めている案内（戦闘の中だけ）。
  BattlePrompt? get _botPrompt => _status.inCombat ? _status.prompt : null;

  /// 案内が無いときの操作（全滅ロール・次へ進む・閉じるは、結果の囲みの中のボタンになる）。
  BattlePrompt _idleOperation() {
    // 味方が全滅したら、閉じる代わりに全滅ロールを行う（行わずに閉じると、《戦闘不能》のまま何も宣言できなくなる）
    if (_wiped) {
      return const BattlePrompt(
        text: '味方が全滅しました。全滅ロールを行ってください。',
        buttons: [
          BattlePromptButton(
            label: '全滅ロールを行う',
            command: _wipeRollCommand,
            style: 'primary',
          ),
        ],
      );
    }
    if (_status.resultPhase) {
      return BattlePrompt(
        text: '戦闘は終了しています。',
        buttons: [
          // 進行ロールの途中なら、残りの進行ロールに進む（遭遇すれば続けて戦闘）。途中では終われない（打ち切るのは、メニューの緊急停止だけ）。
          _status.continues
              ? const BattlePromptButton(
                  label: '次へ進む',
                  command: '?y',
                  style: 'primary',
                )
              : const BattlePromptButton(
                  label: '戦闘を終える',
                  command: '?battle close',
                  style: 'primary',
                ),
        ],
      );
    }
    // 案内の代わりの文は、自分の番かどうかで変える（送った操作の返事が来たかを、これで見分ける）
    return BattlePrompt(text: _canDeclare ? '行動を選んでください。' : '今は操作がありません。');
  }

  /// 全滅した結果の窓の「全滅ロールを行う」：確かめてから、全滅ロールを送る。
  static const _wipeRollCommand = 'local:wipe';

  /// 味方が全滅して、全滅ロールを行うところか（試しの戦闘は、閉じると戦闘前に戻るので行わない）。
  bool get _wiped => _status.resultPhase && (_status.result?.wiped ?? false);

  /// 辞退（?n）で抜けるフェーズか（エンカウント・スタンバイ・ターン終了時など。メインフェーズと行動順ロールは除く）。
  bool get _declinesWithN =>
      !_status.resultPhase &&
      _status.phase.isNotEmpty &&
      _status.phase != 'Action' &&
      _status.phase != 'Initiative';

  /// 操作の窓に出す中身。Bot の案内があればそれ、無ければ今の状況でできる操作。
  _Shown _shownContent({bool busy = false}) {
    final local = localPrompt;
    if (local != null) {
      return _Shown(local.prompt, local.prompt.heading, busy: busy);
    }
    final bot = _botPrompt;
    if (bot == null) return _Shown(_idleOperation(), '操作', busy: busy);
    // 全滅ロールは、参加している人ならだれでも行える
    if (_wiped) return _Shown(_idleOperation(), '戦闘の結果', busy: busy);
    return _Shown(bot, _status.resultPhase ? '戦闘の結果' : bot.heading,
        busy: busy, readOnly: !bot.forMe);
  }

  /// 自分宛ての案内が来たら窓を開く（同じ案内は一度だけ自動で開く）。案内が消えたり他の人宛てに変わったら、自動で開いた窓は閉じる。
  /// 再生の途中は何もしない（再生が終わってから、もう一度ここで決める）。
  void _syncPrompt() {
    if (!mounted) return;
    // 宣言の入力を手元で集めているあいだは、窓を開け閉めせず、処理中の印だけ変える
    if (_declaring || filingGains || localPrompt != null) {
      if (sheetOpen && localPrompt != null) {
        _sheet.value = _shownContent(busy: _processing);
      }
      return;
    }
    final processing = _processing;
    if (sheetOpen) {
      // 再生の途中でも、処理中の印は出す（押せないことを先に示す）。
      if (!_settled && !processing) return;
      final bot = _botPrompt;
      // 結果の操作は下のボタンで行うので、開いたままの窓は閉じる
      if (!processing &&
          (bot == null ||
              !bot.forMe ||
              _resultButtons.isNotEmpty ||
              _gathersInField)) {
        closePromptSheet();
      } else {
        _shownKey = bot?.key ?? _shownKey;
        _sheet.value = _shownContent(busy: processing);
      }
    } else if (!_settled ||
        processing ||
        !_declares ||
        (_botPrompt == null && !_canDeclare)) {
      _shownKey = null;
    } else if (widget.active) {
      // 宣言できるようになったら、すぐに窓を開く（案内が無ければ、宣言の一覧）
      final key = _botPrompt?.key ?? '';
      if (key != _shownKey) {
        _shownKey = key;
        _openDeclaration();
      }
    }
  }

  /// 操作の窓を開く。案内が消えたら閉じる。
  @override
  void openPromptSheet() {
    if (sheetOpen) return;
    _sheet.value = _shownContent(busy: _processing);
    showPromptSheet(
      (_) => ValueListenableBuilder<_Shown?>(
          valueListenable: _sheet,
          builder: (_, shown, _) {
            if (shown == null) return const SizedBox.shrink();
            return BattlePromptSheet(
              key: ValueKey(shown.prompt.key),
              prompt: shown.prompt,
              title: shown.title,
              busy: shown.busy,
              readOnly: shown.readOnly,
              onAnswer: _answer,
              onSendText: _answerText,
            );
          },
        ),
    );
  }

  @override
  void refreshPromptSheet() => _sheet.value = _shownContent(busy: _processing);

  /// 演出のために窓を閉じる。再生が終わったあと、自分宛ての案内があれば、同じ案内でももう一度自動で開く。
  void _closeSheetForPlayback() {
    _shownKey = null;
    closePromptSheet();
  }

  /// 下の宣言のボタンで、今スキルやアイテムを宣言できるか（カウンターなど、自分宛ての選択も同じボタンから開き直せる）。
  bool get _declares {
    final bot = _botPrompt;
    if (bot != null) {
      return bot.forMe && _resultButtons.isEmpty && !_gathersInField;
    }
    return _status.inCombat &&
        _status.started &&
        !_status.resultPhase &&
        (_canDeclare || _declinesWithN);
  }

  /// 宣言のボタンを押したとき：自分宛ての案内があればその窓を、無ければスキルの一覧を開く。
  void _openDeclaration() {
    if (sheetOpen || _processing || !_settled) return;
    if (_botPrompt != null) {
      openPromptSheet();
    } else {
      unawaited(_declare());
    }
  }

  /// 窓で選んだ操作。宣言（?y）は、窓を閉じて演出を見せる（キャラクターが窓に隠れないように）。
  /// 次の案内があれば、処理が終わったあと、もう一度窓を開く。それ以外の操作は窓を開いたままにして、
  /// 処理中の印は戦場の上の帯に出す（窓の並びを変えないため）。
  void _answer(String command) {
    // 手元の案内（宣言の入力）で押したもの。実行処理（?y）は、窓を閉じて演出を見せる
    if (answerLocal(command)) return;
    // 全滅ロールは、終了の案内がほかの人宛てでも行える
    if (command == _wipeRollCommand) {
      _run(command);
      return;
    }
    // ほかの人宛ての案内の操作は押せない（見るだけ）
    if (_botPrompt?.forMe == false) return;
    // スキルの一覧で選んだスキルは、対象などを手元で選んでから1回で宣言する
    final bot = _botPrompt;
    // ターン取得のボタン：ターンは宣言を送るときに取る（ここでは送らずに、そのキャラクターの宣言を手元で選ぶ）
    if (bot != null && command.startsWith('?battle turn ')) {
      final name = command.substring('?battle turn '.length).trim();
      if (name.isNotEmpty) {
        _declare(actor: name);
        return;
      }
    }
    if (bot != null && bot.kind == 'skills' && command.startsWith('?s ')) {
      final value = command.substring(3).trim();
      final choice = bot.choices.where((c) => c.value == value).firstOrNull;
      if (choice != null) {
        _declare(skill: choice.label);
        return;
      }
    }
    if (command == '?y') closePromptSheet();
    _run(command);
  }

  /// 窓の入力欄の文字（?s 番号・数量など）を送る。窓は処理中の印を出して開いたままにする。
  void _answerText(String text) {
    if (answerLocal('?s $text')) return;
    // ほかの人宛ての案内には答えない（見るだけ）
    if (_botPrompt?.forMe == false) return;
    _run('?s $text');
  }

  /// バトルの操作を送る。操作の発言はチャットに出さず、Bot の返事を読み直して画面を更新する。
  /// 送っているあいだは「処理中」にして、操作を押せないようにする。
  Future<void> _send(String command) async {
    _sending = true;
    _answeredKey = _shownContent().prompt.key;
    _answeredAt = DateTime.now();
    _syncPrompt();
    if (mounted) setState(() {});
    final String refusal;
    try {
      refusal = await _battle.command(
        command: command,
        appUserId: widget.session.userId,
      );
    } catch (e) {
      debugPrint('battle send error: $e');
      _sending = false;
      _answeredKey = null;
      if (!mounted) return;
      setState(() {});
      _syncPrompt();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(failureText('送信に失敗しました', e))));
      return;
    }
    // Bot は処理し終えてから返事をするので、すぐに読み直せば結果（次の案内）が見える。
    // 案内が変わっていなければ（Bot が混んでいて待たずに返した、または古い Bot）、少し待ってからもう一度読む。
    await _refresh(fresh: true);
    // 断られたら、その理由を窓で見せる（チャンネルの記録を見なくても、なぜ進まないのかが分かるように）
    if (refusal.isNotEmpty) {
      _sending = false;
      _answeredKey = null;
      await _showResult('できませんでした。\n\n$refusal');
      return;
    }
    if (!_status.inCombat && !_status.finished) {
      // 閉じ終えたら、次の案内は来ないので待たない
      _answeredKey = null;
    } else if (_shownContent().prompt.key == _answeredKey) {
      await Future<void>.delayed(_afterSendDelay);
      await _refresh();
      await Future<void>.delayed(_settleDelay);
      await _refresh();
    }
    _sending = false;
    if (!mounted) return;
    setState(() {});
    _syncPrompt();
  }

  /// ボタンや選択肢から操作を送る。
  /// 戦闘を閉じたら（?battle close）、その結果（試しの戦闘で HP などを戦闘前に戻した記録など）を窓で見せる。
  Future<void> _run(String command) async {
    if (command == '?battle close') {
      await _close();
      return;
    }
    if (command == '?dec') {
      await _declare();
      return;
    }
    if (command == _wipeRollCommand) {
      await _wipeRoll();
      return;
    }
    await _send(command);
  }

  @override
  Future<GainRecordOutcome> recordGain(String item, String list) =>
      widget.session.character.recordGain(
        appUserId: widget.session.userId,
        item: item,
        list: list,
      );

  @override
  Future<GainRecordOutcome> dismissGain(String item) => widget.session
      .character
      .dismissGain(appUserId: widget.session.userId, item: item);

  /// 全滅ロール：確かめてから行い、ダイスロールと記録した内容を窓で見せる。
  /// 戦闘は閉じて、パーティーの全員の結果を記録する（記録できなければ戻して、その理由を見せる）。
  Future<void> _wipeRoll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('全滅ロールを行いますか？'),
        content: const Text(
          '戦闘を終了して1d6を振り、パーティー全員の結果'
          '（経験値・決意・ジルダ・状態・現在地など）を記録します。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('やめる'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('振る'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _sendThenShow(
      () async => (await _battle.wipe(
        appUserId: widget.session.userId,
      )).text.replaceFirst(RegExp(r'^✥全滅ロール\s*'), ''),
      title: '全滅ロール',
      failed: '全滅ロールを送れませんでした',
    );
  }

  /// 降参：確かめてから宣言し、誰が《戦闘不能》になったかと、続けて行った全滅ロールの結果を窓で見せる。
  Future<void> _surrender() async {
    final test = _status.test;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('降参しますか？'),
        content: SingleChildScrollView(
          child: Text(
            '勝機がない、戦闘に時間が掛かりすぎる、パーティーメンバーが不在などのとき、代表者は戦闘を即座に終了できます。\n\n'
            '・パーティーメンバーのキャラクターは全員HP0になり、永続的に《戦闘不能》になります。\n'
            '${test ? '・試しの戦闘なので、全滅ロールは行いません。閉じると、戦闘前の値に戻ります。' : '・続けて全滅ロールを行い、パーティー全員の結果（経験値・決意・ジルダ・状態・現在地など）を記録します。'}',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('続ける'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('降参する'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    // 宣言の入力の途中なら、やめる
    endLocalPrompt();
    await _sendThenShow(
      () async =>
          (await _battle.surrender(appUserId: widget.session.userId)).text,
      title: '降参',
      failed: '降参を送れませんでした',
    );
  }

  /// 戦闘を閉じる。閉じたことだけなら何も出さず、データベースを戻した記録や、行えなかった処理があれば、戦場の中に出す。
  Future<void> _close() => _sendThenShow(
    () async {
      final text = await _battle.close(appUserId: widget.session.userId);
      return text.replaceFirst(RegExp(r'^このチャンネルの戦闘管理を終了しました。\s*'), '');
    },
    title: '戦闘の終了',
    failed: '戦闘を閉じられませんでした',
  );

  /// 戦闘を終える操作を送り、戦況を読み直してから、結果の文（空なら出さない）を戦場の中に出す。
  /// 断られて戦闘が続いているときは、その理由を窓で見せる。
  Future<void> _sendThenShow(
    Future<String> Function() send, {
    required String title,
    required String failed,
  }) async {
    _sending = true;
    setState(() {});
    _syncPrompt();
    String message;
    try {
      message = await send();
    } catch (e) {
      debugPrint('battle end error: $e');
      _sending = false;
      if (!mounted) return;
      setState(() {});
      _syncPrompt();
      _notice(failureText(failed, e));
      return;
    }
    // 読み直して戦闘が閉じていても、記録を読み終えるまでは冒険の画面に戻らない（_sending のあいだは戻らない）
    await _refresh(fresh: true);
    _sending = false;
    if (!mounted) return;
    if (message.trim().isEmpty) {
      setState(() {});
      _syncPrompt();
    } else if (_status.inCombat) {
      await _showResult(message);
    } else {
      setState(() => _report = (title: title, text: message));
    }
  }

  /// 操作の結果の文（空なら出さない）を窓で見せる。閉じたら、今の案内に戻す。
  Future<void> _showResult(String message) async {
    if (!mounted || message.trim().isEmpty) return;
    try {
      await askLocal(
        LocalPrompt(
          text: message,
          kind: 'result',
          buttons: const [
            BattlePromptButton(
              label: '閉じる',
              command: '?n',
              style: 'secondary',
            ),
          ],
        ),
      );
    } finally {
      endLocalPrompt();
      if (mounted) {
        setState(() {});
        _syncPrompt();
      }
    }
  }

  /// 記録待ちの入手（戦闘の結果・遭遇しなかった進行ロール）。
  late List<PendingGain> _runGains = widget.runGains;
  List<PendingGain> get _gains => widget.run != null ? _runGains : _status.gains;

  static String _gainsKey(List<PendingGain> gains) =>
      [for (final g in gains) g.label].join('|');

  /// 記録先をもう聞いて、「あとで記録する」を選んだか。
  bool get _filesLater => _gainsKey(_gains) == _askedGains;

  /// 記録待ちの入手（ドロップなど）の記録先を、窓で選んでもらって記録する。記録した内容は、結果の囲みの中に出す。
  Future<void> _openGains() async {
    if (_declaring || filingGains || localPrompt != null) return;
    try {
      final filing = await fileGains(_gains);
      if (!mounted) return;
      _filed.addAll(filing.records);
      _runGains = filing.left;
      if (filing.records.isNotEmpty) await _refresh();
      if (!mounted) return;
      // 窓を閉じただけなら、もう一度選べるようにしておく
      if (!filing.closed) _askedGains = _gainsKey(_gains);
    } finally {
      endLocalPrompt();
      if (mounted) {
        setState(() {});
        _syncPrompt();
      }
    }
  }

  /// スキルを宣言する。スキル・対象・消費・武器・属性・使用方法は操作の窓（Bot の案内と同じ見た目）で選び、
  /// 実行しますか？で確かめてから1回で宣言する。足りない入力はサーバーに聞く（聞くだけでは戦闘の状態は変わらない）。
  /// 取消はスキルの一覧に戻るだけ、窓を閉じたら宣言をやめるだけで、どちらも何も送らない。
  /// [skill] は一覧で選んだスキル、[actor] は宣言するキャラクター（ターン取得で選んだとき）。
  Future<void> _declare({String? skill, String? actor}) async {
    if (_declaring) return;
    _declaring = true;
    var request = BattleDeclareRequest(skill: skill)..actor = actor;
    var sent = false;
    // 宣言をやめたあとに Bot へ送る操作（行動終了・辞退）
    String? after;
    // スキルの詳細をもう窓で見せたか（見せたら、実行の確認では処理予定だけ出す）
    var shownDetail = false;
    try {
      while (mounted) {
        final outcome = await _ask(request);
        if (!mounted) return;
        switch (outcome.status) {
          case 'need':
            final need = outcome.need!;
            if (need.kind == 'skill') {
              final local = LocalPrompt(
                text: need.choices.isEmpty
                    ? '現在使用できるスキルはありません。'
                    : '使用するスキルを選択してください。',
                choices: need.choices,
                unavailable: need.unavailable,
                buttons: [
                  BattlePromptButton(
                    label: need.decline.isEmpty ? '行動終了' : need.decline,
                    command: '?n',
                    style: 'danger',
                  ),
                ],
              );
              final reply = await askLocal(local);
              if (reply == null) return;
              if (reply == '?n') {
                // 行動終了・辞退は Bot に送る（案内がほかの人宛てなら、何も送らない）
                final bot = _botPrompt;
                if (bot != null) {
                  if (bot.forMe) after = '?n';
                } else if (_canDeclare) {
                  after = '?end';
                } else if (_declinesWithN) {
                  // メインフェーズ以外では辞退を送る（送らないとフェーズが進まない）
                  after = '?n';
                }
                return;
              }
              final answer = local.read(reply);
              if (answer != null) request.answer(need, answer);
              continue;
            }
            final local = LocalPrompt(
              text: need.title,
              kind: 'declare',
              choices: need.choices,
              max: need.max,
              typed: need.repeat,
              input: need.number
                  ? 'number'
                  : need.freeText
                  ? 'text'
                  : '',
              detail: need.detail,
              buttons: const [cancelButton],
            );
            final reply = await askLocal(local);
            if (reply == null) return;
            if (reply == '?n') {
              // 取消：スキルの一覧に戻る
              request = BattleDeclareRequest()..actor = actor;
              shownDetail = false;
              continue;
            }
            final answer = local.read(reply);
            if (answer == null) continue;
            if (need.detail.isNotEmpty) shownDetail = true;
            request.answer(need, answer);
          case 'confirm':
            final preview = outcome.preview;
            final scheduled = preview.indexOf('✥処理予定');
            final local = LocalPrompt(
              text: '実行しますか？',
              kind: 'execute',
              detail: shownDetail && scheduled > 0
                  ? preview.substring(scheduled)
                  : preview,
              buttons: const [
                BattlePromptButton(
                  label: '実行処理',
                  command: '?y',
                  style: 'success',
                ),
                cancelButton,
              ],
            );
            final reply = await askLocal(local);
            if (reply == null) return;
            if (reply != '?y') {
              // 取消：スキルの一覧に戻る
              request = BattleDeclareRequest()..actor = actor;
              shownDetail = false;
              continue;
            }
            request.confirm = true;
          case 'done':
            sent = true;
            return;
          default:
            _notice(outcome.message.isEmpty ? '宣言できませんでした' : outcome.message);
            return;
        }
      }
    } catch (e) {
      debugPrint('battle declare error: $e');
      if (mounted) _notice(failureText('送信に失敗しました', e));
    } finally {
      endLocalPrompt();
      _declaring = false;
      if (mounted) {
        // 宣言は処理し終えてから返事が来るので、すぐ読み直せば結果が見える（二重に送らないための待ちは要らない）
        if (sent) await _refresh();
        if (mounted) {
          setState(() {});
          _syncPrompt();
          if (after != null) unawaited(_send(after));
        }
      }
    }
  }

  /// 宣言をサーバーに聞く（送っているあいだは処理中にする）。
  Future<BattleDeclareOutcome> _ask(BattleDeclareRequest request) async {
    setState(() => _sending = true);
    _syncPrompt();
    try {
      return await _battle.declare(
        request,
        appUserId: widget.session.userId,
      );
    } finally {
      _sending = false;
      if (mounted) {
        setState(() {});
        _syncPrompt();
      }
    }
  }

  void _notice(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// エリア名で探索を始める（?enc エリア名）。
  void _startArea(String area) {
    _run('?enc $area');
  }

  /// 「ログ」：この戦闘の記録を開く。補助の機能なので、押したときだけ読む。
  /// 冒険の戦闘は現在地のエリアのチャンネル、バトルの画面で始めた戦闘はチャットの部屋の記録を読み、同じ所に送る。
  Future<void> _openLog() async {
    final session = widget.session;
    final area = widget.embedded || _status.areaLog;
    Future<AdventureLog> load() async => area
        ? await session.adventure.log(me: session.userId)
        : AdventureLog(
            channel: '',
            messages: await session.chat.fetchMessages(me: session.userId),
          );
    try {
      final log = await load();
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => BattleLogSheet(
          log: log,
          load: load,
          send: (message) => area
              ? session.adventure.send(
                  message: message,
                  appUserId: session.userId,
                )
              : session.chat.send(message: message, appUserId: session.userId),
        ),
      );
    } catch (e) {
      debugPrint('battle log error: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('ログを読めませんでした')));
      }
    }
  }

  /// 自分のキャラクターが今行動できるか（宣言・行動終了を操作に出すか）。結果の段階では出さない。
  bool get _canDeclare =>
      !_status.resultPhase &&
      _status.actors.any((a) => a.mine && _status.actionable.contains(a.name));

  /// 戦闘の結果の囲みの中に出すボタン（次へ進む・終了など。窓は開かない）。
  /// 選んだり書いたりする案内なら空（窓で答えてもらう）。
  List<BattlePromptButton> get _resultButtons {
    if (!_status.inCombat || !_status.resultPhase) return const [];
    final bot = _wiped ? null : _botPrompt;
    if (bot != null && (bot.choices.isNotEmpty || bot.asksInput)) {
      return const [];
    }
    return (bot ?? _idleOperation()).buttons;
  }

  /// 参加者を集めているあいだの操作を、戦場の中のボタンで行うか（選んだり書いたりする案内なら、窓で答えてもらう）。
  bool get _gathersInField {
    final bot = _botPrompt;
    return _status.gathering &&
        !(bot != null && (bot.choices.isNotEmpty || bot.asksInput));
  }

  /// 結果の囲みの中のボタン（次へ進む・戦闘を終える・全滅ロールを行う）。
  List<Widget> _resultActions() {
    final processing = _processing;
    // ほかの人（進行役）が押すのを待っているあいだは、押せない
    //（全滅ロールは、参加している人ならだれでも行える）
    final waits = !_wiped && _botPrompt?.forMe == false;
    return [
      for (final b in _resultButtons)
        BattlePillButton(
          label: processing
              ? '処理中…'
              : waits
              ? '進行役の操作を待っています'
              : b.label,
          style: b.style,
          onTap: processing || waits || filingGains || localPrompt != null
              ? null
              : () => _answer(b.command),
        ),
    ];
  }

  /// 下の欄：スキルやアイテムの宣言だけに使うボタンと、下のすみの小さな操作。
  /// 高さは状況で変わらない（戦場の並びを動かさない）。
  List<Widget> _footerChildren() {
    final processing = _processing;
    final ready = _settled && !processing && _declares;
    return [
      if (_status.inCombat || widget.embedded) ...[
        BattlePillButton(
          label: processing ? '処理中…' : '行動宣言',
          style: ready ? 'primary' : 'secondary',
          // 演出を見せ終えるまでは開かない。重症ロールの結果の窓も、閉じるまで待つ
          onTap: ready ? _openDeclaration : null,
        ),
        const SizedBox(height: 4),
      ],
      // 処理中はログも降参も押せない。
      _utilityRow(enabled: !processing),
    ];
  }

  /// 下のすみの小さな操作：「ログ」（補助）、止まったときの「処理を再開」と、代表者の「降参」（目立たない文字）。
  Widget _utilityRow({required bool enabled}) {
    return Row(
      children: [
        BattleLogButton(onTap: enabled ? _openLog : null),
        const Spacer(),
        // 止まった戦闘を進め直す（Bot が案内を出し直し、自動の処理をもう一度試す）
        if (_stuck && _settled)
          TextButton(
            onPressed: enabled ? () => _run('?battle status') : null,
            child: const Text('処理を再開', style: TextStyle(fontSize: 12)),
          ),
        if (_status.canSurrender)
          BattleSurrender(onTap: enabled ? _surrender : null),
      ],
    );
  }

  /// 戦闘を閉じたあと・遭遇せずに終わったあとに、戦場の中に出すもの（記録・進行ロール・探索の結果）。無ければ null。
  Widget? _endedScene() {
    final label = widget.embedded ? '冒険に戻る' : '閉じる';
    if (_report case final report?) {
      return BattleReportScene(
        area: _area,
        title: report.title,
        text: report.text,
        label: label,
        onClose: () => setState(() => _report = null),
      );
    }
    final local = widget.run;
    if (local == null && !_status.finished) return null;
    final close = _processing || filingGains || localPrompt != null
        ? null
        : local != null
        ? widget.onFinished
        : () => _send('?battle close');
    final run = local ?? _status.run;
    if (run == null) {
      return BattleReportScene(
        area: _area,
        title: '探索の結果',
        text: _status.lastRun,
        label: label,
        onClose: close,
      );
    }
    return BattleRunScene(
      key: ValueKey('${run.area}|${run.from}|${[for (final r in run.rolls) r.die]}'),
      run: run,
      closeLabel: label,
      pending: _gains,
      filed: _filed,
      fileLater: _filesLater,
      onFile: _processing || filingGains ? null : _openGains,
      onClose: close,
    );
  }

  @override
  Widget build(BuildContext context) {
    final inCombat = _status.inCombat;
    final showsResult =
        _error == null && inCombat && _status.resultPhase && _settled;

    Widget body;
    final ended = !inCombat && _error == null ? _endedScene() : null;
    if (ended != null) {
      body = ended;
    } else if (_error != null) {
      body = Center(
        child: Text(_error!, style: TextStyle(color: AppColors.ink)),
      );
    } else if (!inCombat && widget.embedded) {
      // 冒険の画面の中：戦闘が終わったら冒険の画面に戻す。
      // 消えていくあいだは、最後に見ていた画面をそのまま見せる（急に空にしない）
      _finishIfDone();
      if (_lastPage case final page?) return page;
      body = const Center(child: CircularProgressIndicator());
    } else if (!inCombat) {
      body = BattleStartCard(
        onStart: _startArea,
      );
    } else if (!_status.started && !_status.gathering) {
      body = BattleBetweenCard(
        status: _status,
        onOpenAdventure: widget.embedded
            ? widget.onFinished
            : widget.onOpenAdventure,
      );
    } else {
      body = BattleField(
        status: _status,
        actors: _heldActors,
        actingId: _playedCutIn == null ? null : _playedCutIn!.actor?.id ?? '',
        // 戦闘終了のアニメからあとは、キャラクターを薄くする
        hushed: showsResult || _playedCutIn?.kind == BattleCutInKind.ending,
        hidden: _playedCutIn?.kind == BattleCutInKind.progress,
        // 参加者を集めるところも、戦場の中で行う（進行を見せ終えてから浮かべる）
        board: _status.gathering && _status.rolls.length > 1
            ? _Reveal(
                shown: _settled,
                child: BattleRollStrip(
                  rolls: _status.rolls,
                  records: _status.records,
                ),
              )
            : null,
        actions: _gathersInField
            ? _Reveal(
                shown: _settled,
                child: BattleGatherButtons(
                  busy: _processing,
                  onJoin: _status.canJoin ? () => _run('?add party') : null,
                  onStart: _status.isHost && !_status.canJoin
                      ? () => _run('?battle start')
                      : null,
                ),
              )
            : null,
        floats: _floats,
        callouts: _callouts,
        notes: _notes,
        // 達成値を残すのは、その後にカウンターを選ぶときだけ（起点の行動をした人の分）
        lastRolls: {
          if (_counterRootRoll() case final roll?) _status.counterRoot: roll,
        },
        describeState: (name) =>
            widget.session.database.text(name, kind: 'state'),
      );
    }

    // 重症ロールの結果は、閉じるまで戦場の上に重ねる
    //（窓の有無で部品の並びを変えない。戦場のアイコンが作り直されてチラつかないように）。
    body = Stack(
      fit: StackFit.expand,
      children: [
        body,
        if (_cutIn case final shown?
            when inCombat && (_status.started || _status.gathering))
          BattleCutInLayer(
            key: ValueKey(shown.id),
            cutIn: shown.cutIn!,
          ),
        // 戦闘が終わったら、戦場の上にリザルトと、次の操作を出す
        if (showsResult)
          BattleStageCard(
            framed: false,
            child: BattleResultCard(
              result: _status.result,
              pending: _status.gains,
              filed: _filed,
              fileLater: _filesLater,
              notes: _status.resultNotes,
              onFile: _processing || filingGains ? null : _openGains,
              actions: _resultActions(),
            ),
          ),
        if (_injuries.isNotEmpty)
          BattleInjuryCard(injuries: _injuries, onClose: _closeInjuries),
      ],
    );

    // 戦闘中は、フェーズ・ターン・番・知らせを戦場の上に常に出す。
    if (inCombat && (_status.started || _status.gathering) && _error == null) {
      body = Column(
        children: [
          // 処理中の印は、この帯の3段目に出す（窓の中には出さない）。
          BattlePhaseBar(
            status: _heldBar ?? _status,
            busy: _processing,
            playing: _playedCutIn,
          ),
          const SizedBox(height: 8),
          Expanded(child: body),
        ],
      );
    } else if (ended != null) {
      // 戦闘を閉じたあとも、上の帯の場所を空けない（戦場の大きさを変えない）
      final run = widget.run ?? _status.run;
      body = Column(
        children: [
          BattlePhaseBar(
            status: BattleStatus(
              inCombat: true,
              started: true,
              phaseName: _report != null || run == null ? '結果' : '進行ロール',
            ),
            busy: _processing,
          ),
          const SizedBox(height: 8),
          Expanded(child: body),
        ],
      );
    }

    final page = GardenPage(
      header: PageHeader(
        title: widget.embedded ? '冒険' : 'バトル',
        icon: widget.embedded ? Icons.explore_rounded : Icons.shield_rounded,
        onMenu: widget.onOpenMenu,
      ),
      headerGap: 8,
      body: body,
      footer: [_BattleFooter(children: _footerChildren())],
    );
    if (inCombat || ended != null) _lastPage = page;
    return page;
  }

  /// 最後に見せていた戦闘の画面（冒険の画面に戻るときに、消えていくあいだ見せておく）。
  Widget? _lastPage;
}

/// 場所は取ったまま、[shown] になったらふわりと現れる（それまでは押せない）。
class _Reveal extends StatelessWidget {
  const _Reveal({required this.shown, required this.child});

  final bool shown;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !shown,
    child: AnimatedOpacity(
      opacity: shown ? 1 : 0,
      duration: const Duration(milliseconds: 360),
      child: child,
    ),
  );
}

/// 下の欄。高さを変えないように、中身は宣言のボタンと「ログ」の行だけにする。
class _BattleFooter extends StatelessWidget {
  const _BattleFooter({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}
