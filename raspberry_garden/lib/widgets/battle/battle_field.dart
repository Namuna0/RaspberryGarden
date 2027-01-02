import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../theme/app_theme.dart';
import 'battle_actor_dialog.dart';
import 'battle_events.dart';
import 'battle_floats.dart';
import 'battle_start_card.dart';
import 'battle_unit.dart';

/// 戦場の背景の絵（エリアの絵が無いときに出す。戦場では、読み込んでいる間も出す）。
const battleFieldImage = 'assets/images/battle_field.webp';

/// エリアの背景の絵の置き場所（「エリア名.jpg」）。
const areaImageBase =
    'https://pub-4017f1c1663145c19038f1fb2b0f1c26.r2.dev/area/';

/// エリアの背景の絵の URL（試す順）。層のあるエリア（「ザナツダンジョン-旧市街-」など）は、
/// その名前の絵が無ければ、層を除いた名前（「ザナツダンジョン」）の絵を使う。
List<String> areaImageUrls(String area) {
  final name = area.trim();
  if (name.isEmpty) return const [];
  final base = name.replaceFirst(RegExp(r'-[^-]*-$'), '');
  return [
    for (final n in {name, base})
      if (n.isNotEmpty) '$areaImageBase${Uri.encodeComponent(n)}.jpg',
  ];
}

/// 戦場の枠（エリアの絵を敷いた、角の丸い面）。遭遇しなかった進行ロールと、戦闘を終えたあとの記録も、この上に出す。
class BattleStage extends StatelessWidget {
  const BattleStage({super.key, required this.area, required this.child});

  final String area;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    // 半透明の戦場絵の下だけ、従来どおり背景の線画を薄める。
    decoration: glassCard(
      radius: 24,
    ).copyWith(color: AppColors.wallpaperTint),
    clipBehavior: Clip.antiAlias,
    child: Stack(
      children: [
        // 戦場の背景は、エリアの絵（無ければ戦場の絵）
        Positioned.fill(child: BattleBackdrop(area: area)),
        child,
      ],
    ),
  );
}

/// 戦場。上がエネミー、下が味方。行動できるキャラクターは金色に光り、今の番の人は名前の前の三角の印で示す。
/// スキルの発動と成否・接近はキャラクターの上に出し、遭遇・進行・ドロップは戦場の上の知らせにする。
/// フェーズ・ターン・行動順の知らせは、戦場の上の帯（BattlePhaseBar）に出す。
class BattleField extends StatelessWidget {
  const BattleField({
    super.key,
    required this.status,
    required this.floats,
    this.callouts = const [],
    this.notes = const [],
    this.describeState,
    this.lastRolls = const {},
    this.actors,
    this.actingId,
    this.hushed = false,
    this.hidden = false,
    this.board,
    this.actions,
  });

  /// 進行ロールを1回ずつ見せているあいだ、並びを出さない（遭遇する前に、エネミーを見せない）。
  final bool hidden;

  /// 参加者を集めているあいだ、並びの下に出す「参加」「戦闘開始」。
  /// 場所は戦闘のあいだもずっと空けておく（ボタンが消えても、キャラクターの場所を動かさない）。
  final Widget? actions;

  /// 参加者を集めているあいだ、並びの上（エネミーの頭の上の空き）に重ねる、進行ロールの帯。
  final Widget? board;

  /// 今の番の人（演出で見せている行動の人）。無ければ status のもの。
  final String? actingId;

  /// 戦闘終了のアニメからあと、文字と重ならないように、キャラクターを薄くする。
  final bool hushed;

  /// 戦場に出すキャラクター（HP などの見え方）。無ければ status のもの。
  /// サイコロが止まるまでは、前の HP のまま見せるときに使う。
  final List<BattleActor>? actors;

  /// キャラクターごとの最後の発動ロール（達成値を残しておく）。
  final Map<String, BattleCallout> lastRolls;

  /// 状態の名前から効果を読む（長押しの窓で、状態の名前を押したとき）。
  final StateDescriber? describeState;

  final BattleStatus status;
  final List<BattleFloat> floats;

  /// キャラクターの上に出す出来事（スキルの発動と成否・接近）。
  final List<BattleCallout> callouts;

  /// 戦場の上に出す出来事（遭遇・進行・ドロップ）。新しいものを1つ出す。
  final List<BattleCallout> notes;

  @override
  Widget build(BuildContext context) {
    final shown = actors ?? status.standing;
    final enemies = shown.where((a) => !a.isAlly).toList();
    final allies = shown.where((a) => a.isAlly).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        const padding = 8.0;
        final inner = constraints.maxWidth - padding * 2;
        // 3体が並ぶ幅を目安に1体の幅を決める（狭い画面では小さく、広い画面では大きく）。
        final unit = ((inner - 16) / 3).clamp(88.0, 116.0).toDouble();
        return BattleStage(
          area: status.area,
          child: Padding(
            padding: const EdgeInsets.all(padding),
            child: Stack(
              children: [
                Positioned.fill(
                  bottom: BattleGatherButtons.height,
                  child: _content(context, enemies, allies, inner, unit),
                ),
                Positioned(top: 0, left: 0, right: 0, child: _edge(board)),
                Positioned(bottom: 0, left: 0, right: 0, child: _edge(actions)),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 並びに重ねて出し、要らなくなったらふわりと消す（並びの場所は変えない）。
  Widget _edge(Widget? child) => IgnorePointer(
    ignoring: child == null,
    child: AnimatedSwitcher(
      duration: const Duration(milliseconds: 320),
      child: child ?? const SizedBox.shrink(),
    ),
  );

  Widget _content(
    BuildContext context,
    List<BattleActor> enemies,
    List<BattleActor> allies,
    double inner,
    double unit,
  ) {
    return Stack(
      children: [
        // 高さが足りないときは縮めて、全員と知らせを見せる（上や下を切らない）。
        Positioned.fill(
          child: AnimatedOpacity(
            opacity: hidden ? 0 : (hushed ? .12 : 1),
            duration: const Duration(milliseconds: 320),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              // 頭の上のダイスの分だけ背が高いので、並びを少し上に寄せる
              alignment: const Alignment(0, -.3),
              child: SizedBox(
                width: inner,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 8),
                    _row(context, enemies, unit),
                    Container(
                      height: 1,
                      margin: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 6,
                      ),
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                    _row(context, allies, unit),
                  ],
                ),
              ),
            ),
          ),
        ),
        // 戦場の上の知らせは、キャラクターの並びに入れず、上に重ねる
        //（並びに入れると、出たり消えたりするたびに全員の位置がずれる）。
        if (notes.isNotEmpty)
          Positioned(
            top: 0,
            left: 16,
            right: 16,
            child: IgnorePointer(
              child: Center(child: _NoteBanner(note: notes.last)),
            ),
          ),
      ],
    );
  }

  Widget _row(BuildContext context, List<BattleActor> actors, double unit) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 12,
      children: [
        for (final actor in actors)
          BattleUnit(
            // 並びが変わっても、同じ人の肖像（アイコンの画像）を使い回す
            key: ValueKey(actor.id),
            actor: actor,
            width: unit,
            active: status.actionable.contains(actor.name),
            acting: (actingId ?? status.turnHolder) == actor.id,
            floats: floats.where((f) => f.actorId == actor.id).toList(),
            callouts: callouts.where((c) => c.actorId == actor.id).toList(),
            lastRoll: lastRolls[actor.id],
            // 長押しで、そのキャラクターのステータスの窓を開く。
            onLongPress: () => showBattleActorDialog(
              context,
              actor,
              describeState: describeState,
            ),
          ),
      ],
    );
  }
}

/// 戦場の上の知らせ（遭遇・進行ロール・ドロップ）。出来事の見え方で色を変え、ふわっと出す。
class _NoteBanner extends StatelessWidget {
  const _NoteBanner({required this.note});

  final BattleCallout note;

  @override
  Widget build(BuildContext context) {
    final color = switch (note.tone) {
      BattleTone.alert => const Color(0xFFFFE3A3),
      BattleTone.success => const Color(0xFFD5F1E6),
      BattleTone.failure => const Color(0xFFF8D7DE),
      BattleTone.neutral => Colors.white,
    };
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 2),
      child: TweenAnimationBuilder<double>(
        key: ValueKey(note.id),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 300),
        builder: (context, t, child) => Opacity(opacity: t, child: child),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.blush, width: 1),
          ),
          child: Text(
            note.text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              height: 1.3,
            ),
          ),
        ),
      ),
    );
  }
}

/// 戦場の背景。エリアの絵を読み込めたら出し、読み込んでいる間と、絵が無いときは戦場の絵を出す。
/// 上に薄いクリーム色を重ねて、絵は半分だけ透かす（キャラクターの枠や文字を読みやすくする）。
class BattleBackdrop extends StatelessWidget {
  const BattleBackdrop({super.key, required this.area});

  final String area;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Opacity(
        opacity: 0.5,
        child: ColorFiltered(
          colorFilter: ColorFilter.mode(
            AppColors.cream.withValues(alpha: 0.18),
            BlendMode.srcOver,
          ),
          child: AreaPicture(area: area),
        ),
      ),
    );
  }
}

/// エリアの絵（透かさずそのまま）。読み込んでいる間と、絵が無いときは
/// [placeholder] を出す（指定が無ければ戦場の絵）。
/// 戦場の背景と、冒険の画面の大きな絵で使う。
class AreaPicture extends StatelessWidget {
  const AreaPicture({super.key, required this.area, this.placeholder});

  final String area;
  final Widget? placeholder;

  @override
  Widget build(BuildContext context) {
    final fallback =
        placeholder ??
        const Image(image: AssetImage(battleFieldImage), fit: BoxFit.cover);
    Widget picture = fallback;
    // 後ろの候補から順に、読めなかったときの代わりにする
    for (final url in areaImageUrls(area).reversed) {
      final otherwise = picture;
      picture = Image.network(
        url,
        key: ValueKey(url),
        fit: BoxFit.cover,
        gaplessPlayback: true,
        // Web 版では、絵の置き場所が CORS を許していないと読めない。そのときはブラウザの画像として出す
        webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
        frameBuilder: (context, child, frame, synchronous) =>
            frame == null && !synchronous ? fallback : child,
        errorBuilder: (context, error, stackTrace) => otherwise,
      );
    }
    return picture;
  }
}
