import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../garden_magic.dart';
import '../garden_ornament.dart';
import '../home/home_parts.dart';
import 'battle_dice.dart';
import 'battle_face.dart';

/// 戦場いっぱいに出す、区切りのアニメの種類。
/// opening 戦闘開始・phase フェーズ・initiative 行動順ロール・turn チームのターン・
/// actor だれかの行動・ending 戦闘終了。リザルトは、戦闘終了のあとに戦場へ出す（BattleResultCard）。
enum BattleCutInKind { opening, phase, initiative, turn, actor, ending }

/// 行動順ロールの1人分：ダイス目（1d100）と達成値。
typedef InitiativeDice = ({String actorId, int die, double value});

/// 戦闘の区切りに出すアニメ（戦闘開始・フェーズ・行動順ロール・ターン・だれかの行動・戦闘終了）。
/// Bot の出来事（phase・initiative・turn）から作る。何も宣言できないフェーズでも必ず出す。
class BattleCutIn {
  const BattleCutIn({
    required this.kind,
    required this.title,
    this.subtitle = '',
    this.team = '',
    this.turn = 0,
    this.phaseName = '',
    this.enemies = const [],
    this.rolls = const [],
    this.lines = const [],
    this.allyRoll,
    this.enemyRoll,
    this.dice = const [],
    this.actor,
  });

  final BattleCutInKind kind;
  final String title;
  final String subtitle;

  /// どちらのチームのものか（「味方」「敵」。決まっていなければ空）。
  final String team;
  final int turn;

  /// 出しているあいだ、上の帯に出すフェーズの名前。
  final String phaseName;

  /// 戦闘開始：相手の名前、進行ロールの一覧、この戦闘までに起きたこと。
  final List<String> enemies;
  final List<BattleProgressRoll> rolls;
  final List<String> lines;

  /// 行動順ロール：両チームの平均。
  final double? allyRoll;
  final double? enemyRoll;

  /// 行動順ロール：全員のダイス目（古い Bot では空）。
  final List<InitiativeDice> dice;

  /// だれかの行動：行動する人。
  final BattleActor? actor;

  /// 行動順ロールの数字が決まるまで。
  static const rolling = Duration(milliseconds: 1000);

  /// 行動順ロールは「見出し → 全員のサイコロ → チームの平均」の順に見せる
  ///（見出しと、一番上の列のサイコロを重ねない）。見出しを出してから、サイコロを転がし始めるまで。
  static const diceDelay = Duration(milliseconds: 850);

  /// 全員のサイコロを出しておく長さ。
  static const diceShown = Duration(milliseconds: 1900);

  /// チームの平均を出し始めるまで（ダイス目が無ければすぐ）。
  Duration get averageDelay =>
      dice.isEmpty ? Duration.zero : diceDelay + diceShown;

  /// 始まって [ms] ミリ秒のときの、見出しと平均の濃さ（サイコロのあいだは出さない）。
  double opacityAt(double ms) {
    if (dice.isEmpty) return 1;
    final out = (diceDelay.inMilliseconds - ms) / 200;
    final back = (ms - averageDelay.inMilliseconds) / 200;
    return (out > back ? out : back).clamp(0.0, 1.0);
  }

  /// 出している長さ。
  Duration get duration => switch (kind) {
    BattleCutInKind.opening => Duration(
      milliseconds: math.min(2200 + 220 * (rolls.length + lines.length), 4400),
    ),
    BattleCutInKind.phase => const Duration(milliseconds: 1500),
    BattleCutInKind.initiative =>
      const Duration(milliseconds: 2800) + averageDelay,
    BattleCutInKind.turn => const Duration(milliseconds: 1600),
    BattleCutInKind.actor => const Duration(milliseconds: 1200),
    BattleCutInKind.ending => const Duration(milliseconds: 2800),
  };

  /// 戦闘開始（エンカウントフェーズの前に出す）。
  /// [announced] なら、相手と進行ロールの一覧はもう見せているので、見出しだけを出す。
  static BattleCutIn opening(
    BattleStatus status, {
    List<String> lines = const [],
    bool announced = false,
  }) {
    if (announced) {
      return BattleCutIn(
        kind: BattleCutInKind.opening,
        title: '戦闘開始',
        phaseName: 'エンカウントフェーズ',
        lines: lines,
      );
    }
    final now = status.rolls.where((r) => r.now).firstOrNull;
    return BattleCutIn(
      kind: BattleCutInKind.opening,
      title: '戦闘開始',
      subtitle: now == null ? '' : '進行 ${now.step}/${status.rolls.length}',
      phaseName: 'エンカウントフェーズ',
      enemies: [
        for (final a in status.actors)
          if (!a.isAlly) a.name,
      ],
      rolls: status.rolls,
      lines: lines,
    );
  }

  /// 戦闘終了（リザルトフェーズの前に出す）。[outcome] は「勝利」「敗北」「終了」。
  static BattleCutIn ending(String outcome) => BattleCutIn(
    kind: BattleCutInKind.ending,
    title: '戦闘終了',
    subtitle: outcome == '終了' ? '' : outcome,
    phaseName: '戦闘終了',
  );

  /// だれかに行動する番が回ってきた（エネミーも）。戦場にいない人なら null。
  /// [phase] は、その行動のときのフェーズの知らせ（戦況は、もう先のターンに進んでいることがある）。
  static BattleCutIn? forTurn(
    BattleEvent e,
    BattleStatus status,
    BattleEvent? phase,
  ) {
    final actor = status.actors.where((a) => a.id == e.actorId).firstOrNull;
    if (e.kind != 'turn' || actor == null) return null;
    return BattleCutIn(
      kind: BattleCutInKind.actor,
      title: actor.name,
      subtitle: 'の行動',
      team: actor.team,
      turn:
          int.tryParse(phase?.tags.elementAtOrNull(2) ?? '') ?? status.turn,
      phaseName:
          (phase == null
              ? status.inEncounter
              : phase.tags.first == 'Encounter')
          ? 'エンカウントフェーズ'
          : 'メインフェーズ',
      actor: actor,
    );
  }

  /// フェーズの出来事から作る（tags は [フェーズ, チーム, ターン, 最初のターンなら first]）。
  /// 開始アニメを出さないフェーズと、tags を送らない古い Bot では null。
  static BattleCutIn? forPhase(BattleEvent e) {
    if (e.kind == 'initiative') {
      return BattleCutIn(
        kind: BattleCutInKind.initiative,
        title: '行動順ロール',
        subtitle: switch (e.ok) {
          true => '味方チームが先行',
          false => '敵チームが先行',
          null => '同値のため振り直し',
        },
        team: switch (e.ok) {
          true => '味方',
          false => '敵',
          null => '',
        },
        phaseName: '行動順ロール',
        allyRoll: e.roll,
        enemyRoll: e.target,
        dice: [
          // 「ダイス目:達成値:キャラクターID」
          for (final t in e.tags)
            if (RegExp(r'^(\d+):(-?[\d.]+):(.+)$').firstMatch(t) case final m?)
              (
                die: int.parse(m[1]!),
                value: double.tryParse(m[2]!) ?? 0,
                actorId: m[3]!,
              ),
        ],
      );
    }
    if (e.kind != 'phase' || e.tags.isEmpty) return null;
    String tag(int i) => i < e.tags.length ? e.tags[i] : '';
    final team = tag(1);
    final turn = int.tryParse(tag(2)) ?? 0;
    return switch (tag(0)) {
      'Encounter' => const BattleCutIn(
        kind: BattleCutInKind.phase,
        title: 'エンカウントフェーズ',
        phaseName: 'エンカウントフェーズ',
      ),
      'BeforeInitiative' => const BattleCutIn(
        kind: BattleCutInKind.phase,
        title: 'スタンバイフェーズ',
        phaseName: 'スタンバイフェーズ',
      ),
      'Start' => BattleCutIn(
        kind: BattleCutInKind.turn,
        title: tag(3) == 'first' ? 'メインフェーズ' : '$teamのターン',
        subtitle: tag(3) == 'first' ? '$teamのターン' : 'ターン $turn',
        team: team,
        turn: turn,
        phaseName: 'メインフェーズ',
      ),
      'Result' => ending(team),
      _ => null,
    };
  }
}

/// 区切りのアニメを戦場の上に出す。押しても飛ばさない（戦場の長押しなどは、そのまま通す）。
/// 淡い光がふわりと広がり、花の紋がゆっくり回って、花びらの中に文字が浮かぶ。
class BattleCutInLayer extends StatefulWidget {
  const BattleCutInLayer({super.key, required this.cutIn});

  final BattleCutIn cutIn;

  /// 戦いの途中の知らせを、戦場（高さ [height]）の上のほうに出す帯の高さ。
  static double _band(double height) => math.min(150, height * .36);

  @override
  State<BattleCutInLayer> createState() => _BattleCutInLayerState();
}

class _BattleCutInLayerState extends State<BattleCutInLayer>
    with SingleTickerProviderStateMixin {
  static const _inMs = 420.0, _outMs = 320.0;

  late final int _total = widget.cutIn.duration.inMilliseconds;
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: widget.cutIn.duration,
  )..forward();

  /// 全体の濃さ（ふわりと現れて、ふわりと消える）。
  late final Animation<double> _veil = _clock.drive(
    TweenSequence([
      TweenSequenceItem(
        tween: Tween(begin: 0.0, end: 1.0).chain(CurveTween(curve: Curves.easeOut)),
        weight: _inMs,
      ),
      TweenSequenceItem(
        tween: ConstantTween(1.0),
        weight: _total - _inMs - _outMs,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 0.0).chain(CurveTween(curve: Curves.easeIn)),
        weight: _outMs,
      ),
    ]),
  );

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  GardenMagicTone get _tone {
    final cutIn = widget.cutIn;
    if (cutIn.kind == BattleCutInKind.ending) {
      return switch (cutIn.subtitle) {
        '勝利' => GardenMagicTone.gold,
        '敗北' => GardenMagicTone.dusk,
        _ => GardenMagicTone.rose,
      };
    }
    return cutIn.team == '敵' ? GardenMagicTone.violet : GardenMagicTone.rose;
  }

  /// 画面いっぱいに花を舞わせる、大きな区切りか。
  bool get _grand => switch (widget.cutIn.kind) {
    BattleCutInKind.opening || BattleCutInKind.ending => true,
    _ => false,
  };

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => _layer(context, box.maxHeight),
  );

  Widget _layer(BuildContext context, double height) {
    final cutIn = widget.cutIn;
    final still = MediaQuery.disableAnimationsOf(context);
    final tone = _tone;
    final small = cutIn.kind == BattleCutInKind.actor;
    // 戦いの途中の知らせは、キャラクターに重ならないように、戦場の上のほうへ小さく出す
    Widget place(double height, Widget child) => _grand
        ? child
        : Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              height: BattleCutInLayer._band(height),
              width: double.infinity,
              child: child,
            ),
          );
    final emblem = Image.asset(
      HomeIconRing.emblem,
      excludeFromSemantics: true,
      color: tone.petal,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
    // 紋の大きさは、出すものに合わせる（はみ出した分は戦場のふちで切れる）
    final side = _grand ? 430.0 : (small ? 180.0 : 250.0);
    return Semantics(
      liveRegion: true,
      label: [
        cutIn.title,
        cutIn.subtitle,
      ].where((s) => s.isNotEmpty).join(small ? '' : ' '),
      child: IgnorePointer(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: AnimatedBuilder(
            animation: _clock,
            builder: (_, child) => Opacity(
              opacity:
                  _veil.value * cutIn.opacityAt(_clock.value * _total),
              child: child,
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                place(
                  height,
                  CustomPaint(painter: _MistPainter(tone, full: _grand)),
                ),
                place(
                  height,
                  OverflowBox(
                    minWidth: side,
                    maxWidth: side,
                    minHeight: side,
                    maxHeight: side,
                    child: AnimatedBuilder(
                      animation: _clock,
                      child: RepaintBoundary(
                        child: Opacity(
                          opacity: small ? .5 : .42,
                          child: emblem,
                        ),
                      ),
                      builder: (_, child) {
                        final ms = still ? _total : _clock.value * _total;
                        final open = Curves.easeOutCubic.transform(
                          (ms / 900).clamp(0.0, 1.0),
                        );
                        return Transform.rotate(
                          angle:
                              (cutIn.team == '敵' ? -1 : 1) *
                              (ms / 7000 - .5 * (1 - open)),
                          child: Transform.scale(
                            scale: .82 + .18 * open,
                            child: child,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                if (!still)
                  RepaintBoundary(
                    child: CustomPaint(
                      painter: _BreezePainter(
                        _clock,
                        tone: tone,
                        seconds: _total / 1000,
                        count: _grand ? 12 : 5,
                        glad: cutIn.subtitle != '敗北',
                      ),
                    ),
                  ),
                if (_grand) ...[
                  _corner(left: true),
                  _corner(left: false),
                ],
                place(
                  height,
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 340),
                          child: _Content(
                            cutIn: cutIn,
                            clock: _clock,
                            tone: tone,
                            still: still,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 上のすみから下がる、木苺の枝。
  Widget _corner({required bool left}) => Align(
    alignment: left ? Alignment.topLeft : Alignment.bottomRight,
    child: SlideTransition(
      position: _clock.drive(
        Tween(
          begin: Offset(left ? -.4 : .4, left ? -.3 : .3),
          end: Offset.zero,
        ).chain(CurveTween(curve: const Interval(0, .3, curve: Curves.easeOut))),
      ),
      child: Transform.rotate(
        angle: left ? 0 : math.pi,
        child: const Padding(
          padding: EdgeInsets.all(4),
          child: Opacity(
            opacity: gardenArtOpacity,
            child: GardenSprig(width: 104),
          ),
        ),
      ),
    ),
  );
}

/// 後ろに広がる淡い光。戦場が見えたままになるように、薄く色を重ねるだけにする。
/// 大きな区切りでは戦場ぜんたいに、それ以外では上の帯だけに重ねて、下へふわりと消える。
class _MistPainter extends CustomPainter {
  const _MistPainter(this.tone, {required this.full});

  final GardenMagicTone tone;
  final bool full;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final color = tone.mist.withValues(alpha: gardenArtOpacity);
    if (full) {
      canvas.drawRect(rect, Paint()..color = color);
      return;
    }
    final clear = tone.mist.withValues(alpha: 0);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color, color, clear],
          stops: const [0, .6, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_MistPainter old) =>
      old.tone.mist != tone.mist || old.full != full;
}

/// 花びらと、またたく光。
class _BreezePainter extends CustomPainter {
  _BreezePainter(
    this.clock, {
    required this.tone,
    required this.seconds,
    required this.count,
    required this.glad,
  }) : super(repaint: clock);

  final Animation<double> clock;
  final GardenMagicTone tone;
  final double seconds;
  final int count;

  /// 敗北のときだけ、ゆっくり静かに散らす。
  final bool glad;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value * seconds;
    paintGardenBreeze(
      canvas,
      size,
      t,
      color: tone.petal,
      count: count,
      opacity: .5,
      speed: glad ? 1 : .55,
    );
    for (var i = 0; i < count ~/ 2; i++) {
      final a = i * 2.399, d = .22 + .3 * (i * .618 % 1);
      final at = size.center(
        Offset(math.cos(a) * d * size.width, math.sin(a) * d * size.height * .6),
      );
      final blink = math.sin(t * 3.2 + i * 1.7);
      if (blink <= 0) continue;
      paintGardenSparkle(
        canvas,
        at,
        (3 + 5 * (i * .37 % 1)) * blink,
        tone.line.withValues(alpha: .75 * blink),
      );
    }
  }

  @override
  bool shouldRepaint(_BreezePainter old) => old.tone.petal != tone.petal;
}

class _Content extends StatelessWidget {
  const _Content({
    required this.cutIn,
    required this.clock,
    required this.tone,
    required this.still,
  });

  final BattleCutIn cutIn;
  final Animation<double> clock;
  final GardenMagicTone tone;
  final bool still;

  int get _total => cutIn.duration.inMilliseconds;

  /// [from] から [to] ミリ秒のあいだの進み（0 から 1）。
  Animation<double> _part(double from, double to, [Curve curve = Curves.easeOut]) =>
      still
      ? kAlwaysCompleteAnimation
      : clock.drive(
          CurveTween(
            curve: Interval(
              (from / _total).clamp(0.0, 1.0),
              (to / _total).clamp(0.0, 1.0),
              curve: curve,
            ),
          ),
        );

  /// 飾りの文字の見出し。1文字ずつ、下からふわりと浮かぶ。
  Widget _title(String text, double size, {double from = 120}) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, c) in text.characters.indexed)
          _rise(
            _Glyph(c, size: size, color: tone.text),
            from + i * 45,
          ),
      ],
    ),
  );

  Widget _rise(Widget child, double from) {
    final p = _part(from, from + 380, Curves.easeOutCubic);
    return FadeTransition(
      opacity: p,
      child: AnimatedBuilder(
        animation: p,
        child: child,
        builder: (_, child) =>
            Transform.translate(offset: Offset(0, 12 * (1 - p.value)), child: child),
      ),
    );
  }

  Widget _vine({bool below = false}) => CustomPaint(
    size: GardenFlourish.size,
    painter: GardenFlourish(
      progress: _part(80, 900, Curves.easeInOutCubic),
      color: tone.line,
      flipped: below,
    ),
  );

  Widget _text(String text, double size, {Color? color}) => Text(
    text,
    textAlign: TextAlign.center,
    style: TextStyle(
      color: color ?? AppColors.ink,
      fontSize: size,
      height: 1.4,
      fontWeight: FontWeight.bold,
      shadows: const [Shadow(color: Colors.white, blurRadius: 5)],
    ),
  );

  @override
  Widget build(BuildContext context) => switch (cutIn.kind) {
    BattleCutInKind.actor => _actor(),
    BattleCutInKind.opening => _opening(),
    BattleCutInKind.ending => _framed([
      if (cutIn.subtitle.isEmpty)
        _title(cutIn.title, 42)
      else ...[
        _title(cutIn.title, 23),
        _title(cutIn.subtitle, 60, from: 420),
      ],
    ]),
    BattleCutInKind.initiative => _framed([
      _title(cutIn.title, 27),
      const SizedBox(height: 4),
      _initiative(),
    ]),
    _ => _framed([
      _title(cutIn.title, 33),
      if (cutIn.subtitle.isNotEmpty) _title(cutIn.subtitle, 19, from: 420),
    ]),
  };

  /// 上下を蔓の飾りではさむ。
  Widget _framed(List<Widget> children) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _vine(),
      const SizedBox(height: 6),
      ...children,
      const SizedBox(height: 8),
      _vine(below: true),
    ],
  );

  /// だれの行動か：花の輪の中の顔と、その横に名前。
  Widget _actor() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ScaleTransition(
        scale: _part(0, 420, Curves.easeOutBack).drive(Tween(begin: .7, end: 1)),
        child: SizedBox(
          width: 82,
          height: 82,
          child: CustomPaint(
            foregroundPainter: _WreathPainter(_part(60, 620), tone.line),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: tone.petal,
                  border: Border.all(color: Colors.white, width: 3),
                ),
                child: ClipOval(
                  child: BattleActorFace(actor: cutIn.actor!, fontSize: 26),
                ),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(width: 10),
      Flexible(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _rise(_text(cutIn.title, 21, color: tone.text), 120),
            _title(cutIn.subtitle, 17, from: 240),
          ],
        ),
      ),
    ],
  );

  Widget _opening() {
    final now = cutIn.rolls.where((r) => r.now).firstOrNull;
    final names =
        '${cutIn.enemies.take(6).join('、')}'
        '${cutIn.enemies.length > 6 ? ' ほか${cutIn.enemies.length - 6}体' : ''}';
    return _framed([
      _title(cutIn.title, 44),
      if (cutIn.subtitle.isNotEmpty)
        _rise(_text(cutIn.subtitle, 14, color: tone.text), 460),
      const SizedBox(height: 4),
      if (now != null || names.isNotEmpty)
        _rise(_text(now?.text ?? names, 14.5), 560),
      if (cutIn.lines.isNotEmpty) ...[
        const SizedBox(height: 6),
        for (final line in cutIn.lines.take(6)) _rise(_text(line, 12), 640),
      ],
      if (cutIn.rolls.length > 1) ...[
        const SizedBox(height: 8),
        _rise(
          Container(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .6),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: tone.line.withValues(alpha: .5)),
            ),
            child: BattleRollBoard(rolls: cutIn.rolls),
          ),
          720,
        ),
      ],
    ]);
  }

  /// 両チームの平均が転がって決まり、そのあとに先行のチームを出す。
  Widget _initiative() => AnimatedBuilder(
    animation: clock,
    builder: (context, _) {
      // 全員のダイス目が決まってから、チームの平均を転がす
      final ms =
          clock.value * cutIn.duration.inMilliseconds -
          cutIn.averageDelay.inMilliseconds;
      final t = math.max(0.0, ms / BattleCutIn.rolling.inMilliseconds);
      final shown = cutIn.dice.isEmpty || ms >= 0 ? 1.0 : 0.0;
      final ally = cutIn.allyRoll ?? 0, enemy = cutIn.enemyRoll ?? 0;
      final top = math.max(100.0, math.max(ally, enemy));
      final after = ((t - 1) / .25).clamp(0.0, 1.0);
      Widget side(String team, double value, int seed, Color color) {
        final won = after > 0 && cutIn.team == team;
        return Opacity(
          opacity: after > 0 && cutIn.team.isNotEmpty && !won ? .5 : shown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _text('$team 平均', 12, color: color),
              _text(
                t >= 1
                    ? formatNumber(value)
                    : wholeNumber(rollingValue(t, 1, value, seed, top)),
                won ? 28 : 23,
                color: color,
              ),
            ],
          ),
        );
      }

      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 260,
            height: 66,
            child: Row(
              children: [
                Expanded(child: side('味方', ally, 3, GardenMagicTone.rose.text)),
                _text('対', 14, color: tone.line),
                Expanded(child: side('敵', enemy, 11, GardenMagicTone.violet.text)),
              ],
            ),
          ),
          // 先に高さを取っておく（出したときに飾りが動かないように）
          Opacity(
            opacity: after,
            child: Transform.scale(
              scale: 1.15 - .15 * after,
              child: _text(
                cutIn.subtitle,
                18,
                color: after > 0 ? tone.text : null,
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// 飾りの文字の1文字。白い縁取りで、どの絵の上でも読めるようにする。
class _Glyph extends StatelessWidget {
  const _Glyph(this.char, {required this.size, required this.color});

  final String char;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontFamily: 'KaiseiDecol',
      fontFamilyFallback: const [AppTheme.fontFamily],
      fontSize: size,
      height: 1.25,
      fontWeight: FontWeight.w700,
    );
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: size * .035),
      child: ExcludeSemantics(
        child: Stack(
          children: [
            Text(
              char,
              style: style.copyWith(
                foreground: Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = size * .16
                  ..strokeJoin = StrokeJoin.round
                  ..color = Colors.white,
              ),
            ),
            Text(char, style: style.copyWith(color: color)),
          ],
        ),
      ),
    );
  }
}

/// 顔のまわりに、花の輪を編む。
class _WreathPainter extends CustomPainter {
  _WreathPainter(this.progress, this.color) : super(repaint: progress);

  final Animation<double> progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = progress.value;
    if (p <= 0) return;
    final r = size.shortestSide / 2 - 7;
    canvas.translate(size.width / 2, size.height / 2);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = color;
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: r),
      -math.pi / 2,
      math.pi * 2 * p,
      false,
      pen,
    );
    for (var i = 0; i < 12; i++) {
      final bloom = ((p * 12 - i) / 2).clamp(0.0, 1.0);
      if (bloom <= 0) break;
      final a = -math.pi / 2 + math.pi * 2 * i / 12;
      final at = Offset(math.cos(a), math.sin(a)) * r;
      if (i.isEven) {
        paintGardenFlower(canvas, at, 6.5 * bloom);
      } else {
        canvas.drawCircle(at, 2 * bloom, Paint()..color = color);
      }
    }
  }

  @override
  bool shouldRepaint(_WreathPainter old) =>
      old.color != color || old.progress != progress;
}

/// 進行ロールの一覧（初めに全部振った結果）。済んだものは薄く、今の戦闘のものは目立たせる。
class BattleRollBoard extends StatelessWidget {
  const BattleRollBoard({super.key, required this.rolls});

  final List<BattleProgressRoll> rolls;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final r in rolls)
          Opacity(
            opacity: r.done ? .55 : 1,
            child: Container(
              margin: const EdgeInsets.only(bottom: 2),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: r.now
                  ? BoxDecoration(
                      color: AppColors.blush.withValues(alpha: .6),
                      borderRadius: BorderRadius.circular(8),
                    )
                  : null,
              child: Text(
                '${r.step}回目 1d100(${r.die}) ${r.text}${r.done ? '（済）' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 11.5,
                  height: 1.35,
                  fontWeight: r.now ? FontWeight.w900 : FontWeight.w500,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
