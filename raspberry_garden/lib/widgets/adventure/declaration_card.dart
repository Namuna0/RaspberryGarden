import 'package:flutter/material.dart';

import '../../models/adventure_status.dart';
import '../../models/battle_status.dart';
import '../../theme/app_theme.dart';
import 'area_parts.dart';
import 'choice_parts.dart';
import 'facility_parts.dart';

/// 宣言できること（施設のボタンで扱わないもの）。どれも同じ形のボタンで並べる。
/// エリアの行動（進行・採取など）は、押すと宣言する。数の多いスキル・アイテム・レシピは入口だけを出し、押すと一覧の窓が開く。
class DeclarationCard extends StatelessWidget {
  const DeclarationCard({
    super.key,
    required this.town,
    required this.groups,
    required this.onOpenList,
    this.foodSets = const [],
    required this.onFoodSets,
    required this.onSell,
    this.fallen = false,
    this.blocked = const [],
    required this.onBlocked,
    this.progressBlocked = '',
    required this.message,
    required this.loaded,
    required this.loading,
    required this.busy,
    required this.onChoose,
    required this.onReload,
  });

  final bool town;
  final List<AdventureChoiceGroup> groups;

  /// スキル・アイテム・レシピの一覧の窓を開く（null なら押せない）。
  final ValueChanged<AdventureChoiceKind>? onOpenList;

  /// 持っている食べ物で受ける食事のセット効果（今は選べないものも入る）。1つも無ければ入口を出さず、どれも選べなければ押せない。
  final List<FoodSet> foodSets;
  final VoidCallback? onFoodSets;

  /// 所有品を売る窓を開く（町エリアだけ）。
  final VoidCallback? onSell;

  /// 《戦闘不能》《発狂》で行動できない（所有品も売れない）。
  final bool fallen;

  /// まだ報酬を受け取れない（納品できない）受注中のクエスト。
  final List<BlockedQuest> blocked;

  /// まだ報酬を受け取れないクエスト（宣言の名前）の全文を窓で見せる。全文が届いていなければ null。
  final VoidCallback? Function(String label) onBlocked;

  /// 進行ロールを今は振れない理由（達成済みなど。振れる・進行ロールが無いなら空）。
  final String progressBlocked;
  final String message;
  final bool loaded;
  final bool loading;
  final bool busy;
  final ValueChanged<String>? onChoose;
  final VoidCallback onReload;

  @override
  Widget build(BuildContext context) {
    AdventureChoiceGroup? groupOf(AdventureChoiceKind kind) =>
        groups.where((g) => g.kind == kind).firstOrNull;
    // 入口のボタン（スキル・アイテム・レシピ）
    Widget entry(AdventureChoiceKind kind, String counted) {
      final (color, icon, _) = kindStyle(kind);
      final count = groupOf(kind)?.choices.length ?? 0;
      return ChoiceTile(
        key: ValueKey('declare-${kind.name}'),
        choice: AdventureChoice(value: '', title: listTexts(kind).$1),
        caption: count == 0 ? '今使える$countedはありません' : '使える$counted：$count',
        empty: count == 0,
        color: color,
        icon: icon,
        onTap: busy || onOpenList == null || count == 0
            ? null
            : () => onOpenList!(kind),
      );
    }

    final (foodColor, foodIcon, foodCaption) = kindStyle(
      AdventureChoiceKind.foodSet,
    );
    final eatable = FoodSet.anyAvailable(foodSets);
    final tiles = <Widget>[
      // エリアの行動
      for (final g in groups)
        if (!_listedKinds.contains(g.kind))
          for (final c in g.choices)
            ChoiceTile(
              choice: c,
              caption: g.title,
              color: kindStyle(g.kind).$1,
              icon: kindStyle(g.kind).$2,
              onTap: busy || onChoose == null ? null : () => onChoose!(c.value),
            ),
      if (loaded) ...[
        entry(AdventureChoiceKind.skill, 'スキル'),
        entry(AdventureChoiceKind.item, 'アイテム'),
        if (groupOf(AdventureChoiceKind.recipe) != null)
          entry(AdventureChoiceKind.recipe, 'レシピ書'),
        if (foodSets.isNotEmpty)
          ChoiceTile(
            key: const ValueKey('food-sets'),
            choice: const AdventureChoice(value: '', title: 'セット効果'),
            caption: eatable ? foodCaption : FoodSet.blockedNote(foodSets),
            empty: !eatable,
            color: foodColor,
            icon: foodIcon,
            onTap: busy || !eatable ? null : onFoodSets,
          ),
      ],
      if (town)
        ChoiceTile(
          key: const ValueKey('sell-button'),
          choice: const AdventureChoice(value: '', title: '所有品を売る'),
          caption: fallen ? '行動できないあいだは売れません' : '町なら何処でも、価値と同じ値段',
          empty: fallen,
          color: const Color(0xFF9A8FB0),
          icon: Icons.balance_rounded,
          onTap: busy ? null : onSell,
        ),
    ];
    final note = !loaded
        ? (loading
              ? '読み込んでいます…'
              : [
                  '読み込めませんでした。右上から読み直せます。',
                  if (message.isNotEmpty) '理由：$message',
                ].join('\n'))
        : message;
    return AreaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            icon: Icons.auto_awesome_rounded,
            title: '宣言できること',
            trailing: loading || busy
                ? const BusyMark()
                : IconButton(
                    tooltip: '読み直す',
                    onPressed: onReload,
                    icon: Icon(
                      Icons.refresh_rounded,
                      size: 18,
                      color: AppColors.inkSoft,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
          ),
          const SizedBox(height: 4),
          Text(
            town
                ? '施設で宣言する以外の、今できることです。\n町では、所有品のアイテムを使えます。'
                : '進行・採取・スキルなど、今できることです。\nここでは、所持品に入れたアイテムだけを使えます。',
            style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
          ),
          if (note.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              note,
              style: TextStyle(fontSize: 13, color: AppColors.inkSoft),
            ),
          ],
          if (progressBlocked.isNotEmpty)
            BlockedChoice(name: '進行ロール', reason: progressBlocked),
          const SizedBox(height: 4),
          for (final tile in tiles)
            Padding(padding: const EdgeInsets.only(top: 6), child: tile),
          if (blocked.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              'まだ報酬を受け取れないクエスト',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: AppColors.ink,
              ),
            ),
            for (final q in blocked)
              BlockedChoice(
                name: q.name,
                reason: q.reason,
                onTap: onBlocked(q.label),
              ),
          ],
        ],
      ),
    );
  }
}

/// 数が多いので、入口だけを出して一覧の窓で選ぶ種類。
const _listedKinds = {
  AdventureChoiceKind.skill,
  AdventureChoiceKind.item,
  AdventureChoiceKind.recipe,
};

/// 宣言できる手段の一覧。種類（と施設）ごとにまとめて並べる。
class ChoiceMenu extends StatelessWidget {
  const ChoiceMenu({
    super.key,
    required this.prompt,
    required this.busy,
    required this.onChoose,
    required this.onCancel,
    required this.shopOpen,
    required this.onToggleShop,
  });

  final BattlePrompt prompt;
  final bool busy;
  final ValueChanged<String> onChoose;
  final VoidCallback onCancel;

  /// 共通商店の品を開いているか（品が多いので、ふだんは畳んでおく）。
  final bool shopOpen;
  final VoidCallback onToggleShop;

  @override
  Widget build(BuildContext context) {
    final all = groupAdventureChoices(prompt.choices);
    bool isShop(AdventureChoiceGroup g) =>
        g.kind == AdventureChoiceKind.shop &&
        g.title.startsWith(commonShopPrefix);
    final groups = [
      for (final g in all)
        if (!isShop(g)) g,
    ];
    final shop = [
      for (final g in all)
        if (isShop(g)) g,
    ];
    return AreaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            icon: Icons.auto_awesome_rounded,
            title: 'なにをしますか？',
            trailing: busy
                ? const BusyMark()
                : TextButton.icon(
                    onPressed: onCancel,
                    icon: const Icon(Icons.close_rounded, size: 16),
                    label: const Text('やめる'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.inkSoft,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
          ),
          for (final group in groups) ...[
            const SizedBox(height: 14),
            _ChoiceGroup(group: group, enabled: !busy, onChoose: onChoose),
          ],
          if (shop.isNotEmpty) ...[
            const SizedBox(height: 14),
            CommonShopToggle(open: shopOpen, onToggle: onToggleShop),
            if (shopOpen)
              for (final group in shop) ...[
                const SizedBox(height: 14),
                _ChoiceGroup(group: group, enabled: !busy, onChoose: onChoose),
              ],
          ],
        ],
      ),
    );
  }
}

class _ChoiceGroup extends StatelessWidget {
  const _ChoiceGroup({
    required this.group,
    required this.enabled,
    required this.onChoose,
  });

  final AdventureChoiceGroup group;
  final bool enabled;
  final ValueChanged<String> onChoose;

  @override
  Widget build(BuildContext context) {
    final (color, icon, caption) = kindStyle(group.kind);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Text(
              group.title,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: AppColors.inkSoft),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        for (final choice in group.choices)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: ChoiceTile(
              choice: choice,
              color: color,
              icon: icon,
              onTap: enabled ? () => onChoose(choice.value) : null,
            ),
          ),
      ],
    );
  }
}
