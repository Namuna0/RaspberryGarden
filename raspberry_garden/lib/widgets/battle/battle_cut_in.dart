import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../home/home_parts.dart';
import 'battle_dice.dart';

/// 戦場いっぱいに出す、開始アニメの種類。
enum BattleCutInKind { opening, phase, initiative, turn, result }

/// 戦闘の区切りに出す開始アニメ（戦闘開始・フェーズ・行動順ロール・ターン・リザルト）。
/// Bot の出来事（phase・initiative）から作る。何も宣言できないフェーズでも必ず出す。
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

  /// 行動順ロールの数字が決まるまで。
  static const rolling = Duration(milliseconds: 1000);

  /// 出している長さ。
  Duration get duration => switch (kind) {
    BattleCutInKind.opening => Duration(
      milliseconds: math.min(2200 + 220 * (rolls.length + lines.length), 4400),
    ),
    BattleCutInKind.phase => const Duration(milliseconds: 1300),
    BattleCutInKind.initiative => const Duration(milliseconds: 2800),
    BattleCutInKind.turn => const Duration(milliseconds: 1500),
    BattleCutInKind.result => const Duration(milliseconds: 1700),
  };

  /// 戦闘開始（エンカウントフェーズの前に出す）。
  static BattleCutIn opening(
    BattleStatus status, {
    List<String> lines = const [],
  }) {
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
      'Result' => BattleCutIn(
        kind: BattleCutInKind.result,
        title: 'リザルトフェーズ',
        subtitle: team,
        phaseName: 'リザルトフェーズ',
      ),
      _ => null,
    };
  }
}

/// 開始アニメを戦場の上に出す。押すと、次へ進める。
class BattleCutInLayer extends StatefulWidget {
  const BattleCutInLayer({super.key, required this.cutIn, this.onSkip});

  final BattleCutIn cutIn;
  final VoidCallback? onSkip;

  @override
  State<BattleCutInLayer> createState() => _BattleCutInLayerState();
}

class _BattleCutInLayerState extends State<BattleCutInLayer>
    with SingleTickerProviderStateMixin {
  static const _inMs = 320.0, _outMs = 220.0;

  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: widget.cutIn.duration,
  )..forward();

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  /// 帯の色。味方は操作の色、敵は暗い赤、フェーズは文字の色。
  Color get _base => switch (widget.cutIn.team) {
    '味方' => Color.lerp(AppColors.raspberry, Colors.black, .12)!,
    '敵' => Color.lerp(AppColors.danger, Colors.black, .48)!,
    _ => AppColors.ink,
  };

  @override
  Widget build(BuildContext context) {
    final cutIn = widget.cutIn;
    final still = MediaQuery.disableAnimationsOf(context);
    final emblem = Image.asset(
      HomeIconRing.emblem,
      excludeFromSemantics: true,
      color: Colors.white,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
    final body = _Content(cutIn: cutIn, clock: _clock);
    return Semantics(
      liveRegion: true,
      label: [cutIn.title, cutIn.subtitle].where((s) => s.isNotEmpty).join(' '),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onSkip,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: AnimatedBuilder(
            animation: _clock,
            child: RepaintBoundary(child: emblem),
            builder: (context, emblem) {
              final total = cutIn.duration.inMilliseconds;
              final ms = _clock.value * total;
              final enter = Curves.easeOutCubic.transform(
                (ms / _inMs).clamp(0.0, 1.0),
              );
              final leave = ((total - ms) / _outMs).clamp(0.0, 1.0);
              // 敵のものは右から、それ以外は左から入る
              final from = cutIn.team == '敵' ? 1.0 : -1.0;
              return Opacity(
                opacity: enter * leave,
                child: ColoredBox(
                  color: Color.lerp(_base, Colors.black, .35)!.withValues(
                    alpha: .34,
                  ),
                  child: Center(
                    child: Transform.scale(
                      scaleY: still ? 1 : .2 + .8 * enter,
                      child: _Band(
                        color: _base,
                        emblem: Transform.rotate(
                          angle: still ? 0 : from * -ms / 2600,
                          child: emblem,
                        ),
                        child: Transform.translate(
                          offset: Offset(still ? 0 : from * 70 * (1 - enter), 0),
                          child: body,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// 横いっぱいの帯。上下に金の線を引き、後ろで魔法陣を回す。
class _Band extends StatelessWidget {
  const _Band({required this.color, required this.emblem, required this.child});

  final Color color;
  final Widget emblem;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final gold = Color.lerp(AppColors.gilt, const Color(0xFFFFE6A8), .6)!;
    Widget line() => Container(
      height: 2,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [gold.withValues(alpha: 0), gold, gold.withValues(alpha: 0)],
        ),
      ),
    );
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            color.withValues(alpha: .72),
            color.withValues(alpha: .95),
            color.withValues(alpha: .72),
          ],
        ),
      ),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned.fill(
            child: OverflowBox(
              minWidth: 300,
              maxWidth: 300,
              minHeight: 300,
              maxHeight: 300,
              child: Opacity(opacity: .26, child: emblem),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
            child: Center(heightFactor: 1, child: child),
          ),
          Positioned(top: 5, left: 0, right: 0, child: line()),
          Positioned(bottom: 5, left: 0, right: 0, child: line()),
        ],
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const _Content({required this.cutIn, required this.clock});

  final BattleCutIn cutIn;
  final Animation<double> clock;

  static const _soft = Color(0xFFFFE9B8);

  Widget _text(String text, double size, {Color color = Colors.white}) => Text(
    text,
    textAlign: TextAlign.center,
    style: TextStyle(
      color: color,
      fontSize: size,
      height: 1.35,
      letterSpacing: size > 20 ? 3 : 1,
      fontWeight: FontWeight.w900,
      shadows: const [Shadow(color: Color(0x99000000), blurRadius: 6)],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final cutIn = this.cutIn;
    final now = cutIn.rolls.where((r) => r.now).firstOrNull;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(fit: BoxFit.scaleDown, child: _text(cutIn.title, 28)),
        if (cutIn.kind == BattleCutInKind.initiative)
          _initiative()
        else if (cutIn.subtitle.isNotEmpty)
          _text(cutIn.subtitle, 16, color: _soft),
        if (cutIn.kind == BattleCutInKind.opening) ...[
          const SizedBox(height: 4),
          _text(
            now?.text ?? '${cutIn.enemies.take(6).join('、')}'
                '${cutIn.enemies.length > 6 ? ' ほか${cutIn.enemies.length - 6}体' : ''}',
            14,
          ),
          if (cutIn.lines.isNotEmpty) ...[
            const SizedBox(height: 6),
            for (final line in cutIn.lines.take(6)) _text(line, 11.5),
          ],
          if (cutIn.rolls.length > 1) ...[
            const SizedBox(height: 8),
            BattleRollBoard(rolls: cutIn.rolls, onDark: true),
          ],
        ],
      ],
    );
  }

  /// 両チームの平均が転がって決まり、そのあとに先行のチームを出す。
  Widget _initiative() => AnimatedBuilder(
    animation: clock,
    builder: (context, _) {
      final ms = clock.value * cutIn.duration.inMilliseconds;
      final t = ms / BattleCutIn.rolling.inMilliseconds;
      final ally = cutIn.allyRoll ?? 0, enemy = cutIn.enemyRoll ?? 0;
      final top = math.max(100.0, math.max(ally, enemy));
      final after = ((t - 1) / .25).clamp(0.0, 1.0);
      Widget side(String team, double value, int seed) {
        final won = after > 0 && cutIn.team == team;
        return Opacity(
          opacity: after > 0 && cutIn.team.isNotEmpty && !won ? .6 : 1,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _text('$team 平均', 12, color: _soft),
              _text(
                t >= 1
                    ? formatNumber(value)
                    : wholeNumber(rollingValue(t, 1, value, seed, top)),
                won ? 26 : 22,
              ),
            ],
          ),
        );
      }

      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 62,
            child: Row(
              children: [
                Expanded(child: side('味方', ally, 3)),
                _text('対', 14, color: _soft),
                Expanded(child: side('敵', enemy, 11)),
              ],
            ),
          ),
          // 先に高さを取っておく（出したときに帯が伸びないように）
          Opacity(
            opacity: after,
            child: Transform.scale(
              scale: 1.25 - .25 * after,
              child: _text(cutIn.subtitle, 18, color: _soft),
            ),
          ),
        ],
      );
    },
  );
}

/// 進行ロールの一覧（初めに全部振った結果）。済んだものは薄く、今の戦闘のものは目立たせる。
class BattleRollBoard extends StatelessWidget {
  const BattleRollBoard({super.key, required this.rolls, this.onDark = false});

  final List<BattleProgressRoll> rolls;

  /// 暗い帯の上に出すか（文字を白くする）。
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final ink = onDark ? Colors.white : AppColors.ink;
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
                      color: onDark
                          ? Colors.white.withValues(alpha: .22)
                          : AppColors.blush.withValues(alpha: .6),
                      borderRadius: BorderRadius.circular(8),
                    )
                  : null,
              child: Text(
                '${r.step}回目 1d100(${r.die}) ${r.text}${r.done ? '（済）' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: ink,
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
