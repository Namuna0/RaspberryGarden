import 'package:flutter/material.dart';

import '../../models/adventure_status.dart';
import '../../models/battle_status.dart';
import '../../theme/app_theme.dart';
import 'area_parts.dart';

/// パーティー。メンバーを並べ、結成・参加・離脱のボタンを出す。
/// だれもいなければ「結成」、ほかの人がいれば「参加」、入っていれば「離脱」。
class PartyCard extends StatelessWidget {
  const PartyCard({
    super.key,
    required this.party,
    required this.me,
    required this.busy,
    required this.onJoin,
    required this.onLeave,
  });

  final AdventureParty party;
  final String me;
  final bool busy;
  final VoidCallback onJoin;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final locked = party.locked.isNotEmpty;
    final enabled = !busy && !locked;
    final label = party.joined
        ? '離脱する'
        : party.members.isEmpty
        ? 'パーティーを結成する'
        : 'パーティーに参加する';
    return AreaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            icon: Icons.groups_rounded,
            title: 'パーティー',
            trailing: Text(
              '${party.members.length}人',
              style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
            ),
          ),
          const SizedBox(height: 8),
          if (party.members.isEmpty)
            Text(
              'まだだれも組んでいません。結成すると、同じエリアの仲間が参加でき、移動や進行を一緒に行えます。',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.inkSoft,
                height: 1.5,
              ),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final m in party.members)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: m == me
                          ? AppColors.blush.withValues(alpha: 0.6)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: m == me ? AppColors.raspberry : AppColors.blush,
                      ),
                    ),
                    child: Text(
                      m == me ? '$m（自分）' : m,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
              ],
            ),
          if (locked) ...[
            const SizedBox(height: 8),
            Text(
              party.locked,
              style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
            ),
          ],
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: party.joined
                ? TextButton.icon(
                    onPressed: enabled ? onLeave : null,
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: Text(label),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.danger,
                    ),
                  )
                : FilledButton.icon(
                    onPressed: enabled ? onJoin : null,
                    icon: Icon(
                      party.members.isEmpty
                          ? Icons.flag_rounded
                          : Icons.group_add_rounded,
                      size: 18,
                    ),
                    label: Text(label),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.raspberry,
                      foregroundColor: AppColors.onAccent,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// ほかの人の宣言の途中。宣言した人が離れて止まったときのために、だれでも閉じられる。
class WaitingCard extends StatelessWidget {
  const WaitingCard({
    super.key,
    required this.prompt,
    required this.busy,
    required this.onClose,
    this.blocking = true,
  });

  final BattlePrompt prompt;
  final bool busy;
  final VoidCallback onClose;

  /// ほかの方の宣言が終わるまで、こちらの宣言を待つか。1回で宣言できる Bot では待たない（知らせだけ出す）。
  final bool blocking;

  @override
  Widget build(BuildContext context) => AreaCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (blocking)
              const BusyMark()
            else
              Icon(
                Icons.people_alt_rounded,
                size: 18,
                color: AppColors.inkSoft,
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                blocking
                    ? 'ほかの方が宣言しています。終わるまで少しお待ちください。'
                    : 'ほかの方が宣言しています。あなたの宣言は、そのまま行えます。',
                style: TextStyle(fontSize: 13, color: AppColors.inkSoft),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: busy ? null : onClose,
            icon: const Icon(Icons.close_rounded, size: 16),
            label: const Text('この宣言を閉じる'),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.inkSoft,
              visualDensity: VisualDensity.compact,
            ),
          ),
        ),
      ],
    ),
  );
}

/// 同じエリアで、ほかの人が始めている戦闘。自分の操作は止めず、戦闘を始める前なら参加できる。
class OtherBattlesCard extends StatelessWidget {
  const OtherBattlesCard({
    super.key,
    required this.battles,
    required this.onJoin,
  });

  final List<OtherBattle> battles;

  /// 参加する（そこにいる人の名前を渡す）。null なら今は参加できない。
  final void Function(String member)? onJoin;

  @override
  Widget build(BuildContext context) => AreaCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(icon: Icons.shield_rounded, title: 'ほかの冒険者の戦闘'),
        for (final battle in battles) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  battle.members.join('、'),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.ink,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              if (battle.canJoin)
                FilledButton.icon(
                  onPressed: onJoin == null
                      ? null
                      : () => onJoin!(battle.members.first),
                  icon: const Icon(Icons.group_add_rounded, size: 18),
                  label: const Text('参加する'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.raspberry,
                    foregroundColor: AppColors.onAccent,
                  ),
                )
              else
                Text(
                  '戦闘中',
                  style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
                ),
            ],
          ),
        ],
      ],
    ),
  );
}

/// 戦闘の画面が開いているとき。
class BattleBanner extends StatelessWidget {
  const BattleBanner({super.key, required this.onOpen});

  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => AreaCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          icon: Icons.shield_rounded,
          title: '戦闘が始まっています',
          color: AppColors.danger,
        ),
        const SizedBox(height: 6),
        Text(
          '遭遇・探索・戦闘のあいだは、戦場の画面で操作します。',
          style: TextStyle(fontSize: 13, color: AppColors.inkSoft),
        ),
        const SizedBox(height: 12),
        _GradientButton(
          label: '戦場を開く',
          icon: Icons.shield_rounded,
          onPressed: onOpen,
        ),
      ],
    ),
  );
}

/// 大きな苺色のボタン。
class _GradientButton extends StatelessWidget {
  const _GradientButton({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Container(
        height: 54,
        decoration: BoxDecoration(
          gradient: AppColors.gradient,
          borderRadius: BorderRadius.circular(27),
          boxShadow: [
            BoxShadow(
              color: AppColors.raspberry.withValues(alpha: 0.14),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(27),
            onTap: enabled ? onPressed : null,
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, color: AppColors.onAccent, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: const TextStyle(
                      color: AppColors.onAccent,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AdventureErrorCard extends StatelessWidget {
  const AdventureErrorCard({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => AreaCard(
    child: Row(
      children: [
        Icon(Icons.cloud_off_rounded, color: AppColors.inkSoft),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: TextStyle(fontSize: 13, color: AppColors.ink),
          ),
        ),
        TextButton(onPressed: onRetry, child: const Text('再読み込み')),
      ],
    ),
  );
}
