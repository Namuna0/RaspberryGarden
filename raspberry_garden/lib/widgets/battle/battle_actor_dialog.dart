import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';

/// 状態の名前から、その効果の文章を読む。見つからなければ null。
typedef StateDescriber = Future<String?> Function(String name);

/// 戦場のキャラクターを長押ししたときの窓。HP などの資源・防御点・付与されている状態を出す。
/// 状態の名前を押すと、その状態の効果を出す（describeState があるとき）。
Future<void> showBattleActorDialog(
  BuildContext context,
  BattleActor actor, {
  StateDescriber? describeState,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) =>
        BattleActorDialog(actor: actor, describeState: describeState),
  );
}

/// 状態の表示（「魔刃×2」など）から、状態の名前（「魔刃」）を取り出す。
String stateNameOf(String shown) =>
    shown.replaceFirst(RegExp(r'×\d+$'), '').trim();

class BattleActorDialog extends StatelessWidget {
  const BattleActorDialog({super.key, required this.actor, this.describeState});

  final BattleActor actor;

  /// 状態の効果を読む。無ければ、状態の名前は押せない。
  final StateDescriber? describeState;

  /// 資源の並びの決まり。ここに無い名前は、後ろにもとの順で出す。
  static const _rank = ['HP', 'SAN', 'SP', 'MP', 'ACT'];

  List<BattleResource> get _resources {
    int rankOf(BattleResource r) {
      final at = _rank.indexOf(r.name);
      return at < 0 ? _rank.length : at;
    }

    final seen = <String>{};
    final list = [
      ...actor.resources,
      // ACT は資源の一覧に無いことがあるので、別に足す。
      BattleResource(name: 'ACT', value: actor.act, max: 0),
    ].where((r) => seen.add(r.name)).toList();
    final order = [for (var i = 0; i < list.length; i++) i];
    order.sort((a, b) {
      final byRank = rankOf(list[a]).compareTo(rankOf(list[b]));
      return byRank != 0 ? byRank : a.compareTo(b);
    });
    return [for (final i in order) list[i]];
  }

  /// 付与されている状態。《接近》は状態の一覧に無いので、先頭に足す。
  List<String> get _states => [
    if (actor.approached && !actor.buffs.any((b) => b.startsWith('接近'))) '接近',
    ...actor.buffs,
  ];

  @override
  Widget build(BuildContext context) {
    final defense = actor.defense;
    final states = _states;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 360),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
        decoration: glassCard(radius: 24, opacity: 0.97),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                actor.name,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                [
                  actor.isAlly ? '味方' : 'エネミー',
                  if (actor.state.isNotEmpty) actor.state,
                ].join('・'),
                style: const TextStyle(color: AppColors.inkSoft, fontSize: 12),
              ),
              const SizedBox(height: 12),
              for (final r in _resources)
                _line(
                  r.name,
                  r.max > 0
                      ? '${formatNumber(r.value)} / ${formatNumber(r.max)}'
                      : formatNumber(r.value),
                ),
              if (defense != null) _line('防御点', formatNumber(defense)),
              const SizedBox(height: 10),
              const Text(
                '付与されている状態',
                style: TextStyle(
                  color: AppColors.raspberry,
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              if (states.isEmpty)
                const Text(
                  'なし',
                  style: TextStyle(color: AppColors.inkSoft, fontSize: 13),
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [for (final s in states) _chip(context, s)],
                ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.raspberry,
                  ),
                  child: const Text('閉じる'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _line(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        SizedBox(
          width: 72,
          child: Text(
            label,
            style: const TextStyle(color: AppColors.inkSoft, fontSize: 13),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _chip(BuildContext context, String text) {
    final describe = describeState;
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.blush.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '《$text》',
        style: TextStyle(
          color: AppColors.ink,
          fontSize: 12.5,
          // 押せる状態の名前は、下線で示す
          decoration: describe == null ? null : TextDecoration.underline,
          decorationColor: AppColors.raspberry,
        ),
      ),
    );
    if (describe == null) return chip;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => showDialog<void>(
        context: context,
        builder: (_) => StateEffectDialog(
          name: stateNameOf(text),
          effect: describe(stateNameOf(text)),
        ),
      ),
      child: chip,
    );
  }
}

/// 状態の効果の窓。読み終わるまでは読み込み中を出す。
class StateEffectDialog extends StatelessWidget {
  const StateEffectDialog({super.key, required this.name, required this.effect});

  final String name;
  final Future<String?> effect;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 380, maxHeight: 520),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
        decoration: glassCard(radius: 24, opacity: 0.98),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '《$name》',
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            Flexible(
              child: FutureBuilder<String?>(
                future: effect,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.raspberry,
                        ),
                      ),
                    );
                  }
                  final text = snapshot.hasError
                      ? '効果を読めませんでした。'
                      : (snapshot.data?.trim().isNotEmpty ?? false)
                      ? snapshot.data!.trim()
                      : 'この状態の効果は見つかりませんでした。';
                  return SingleChildScrollView(
                    child: SelectableText(
                      text,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.raspberry,
                ),
                child: const Text('閉じる'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
