import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../theme/app_theme.dart';
import '../info_card.dart';
import 'battle_actor_dialog.dart';
import 'battle_events.dart';
import 'battle_floats.dart';
import 'battle_unit.dart';

/// 戦場の背景の絵（仮の絵。差し替えるときは、この画像ファイルを置き換える）。
const battleFieldImage = 'assets/images/battle_field.webp';

/// 戦場。上がエネミー、下が味方。行動できるキャラクターは金色に光り、今の番の人は「▶」で示す。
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
  });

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
    if (!status.started) {
      return const Center(
        child: InfoCard(text: '参加者を集めています。\nチャットで「?add party」と入力してください。'),
      );
    }

    final shown = actors ?? status.actors;
    final enemies = shown.where((a) => !a.isAlly).toList();
    final allies = shown.where((a) => a.isAlly).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        const padding = 8.0;
        final inner = constraints.maxWidth - padding * 2;
        // 3体が並ぶ幅を目安に1体の幅を決める（狭い画面では小さく、広い画面では大きく）。
        final unit = ((inner - 16) / 3).clamp(88.0, 116.0).toDouble();
        return Container(
          padding: const EdgeInsets.all(padding),
          // 戦場の背景の絵（仮）。上に薄いクリーム色を重ねて、キャラクターの枠や文字を読みやすくする。
          decoration: glassCard(radius: 24, opacity: 0).copyWith(
            image: DecorationImage(
              image: const AssetImage(battleFieldImage),
              fit: BoxFit.cover,
              // 絵は半分だけ透かす（後ろの庭の背景が透けて見える）。
              opacity: 0.5,
              colorFilter: ColorFilter.mode(
                AppColors.cream.withValues(alpha: 0.18),
                BlendMode.srcOver,
              ),
            ),
          ),
          child: Stack(
            children: [
              // 高さが足りないときは縮めて、全員と知らせを見せる（上や下を切らない）。
              Positioned.fill(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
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
          ),
        );
      },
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
            actor: actor,
            width: unit,
            active: status.actionable.contains(actor.name),
            acting:
                status.turnHolder.isNotEmpty && status.turnHolder == actor.id,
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
            style: const TextStyle(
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
