import 'package:flutter/material.dart';

import '../../models/adventure_status.dart';
import '../../theme/app_theme.dart';
import 'area_parts.dart';
import 'choice_parts.dart';

/// 施設の名前に合う印。
IconData facilityIcon(String name) {
  if (name.contains('宿')) return Icons.hotel_rounded;
  if (name.contains('酒場')) return Icons.local_bar_rounded;
  if (name.contains('市場') || name.contains('店') || name.contains('商')) {
    return Icons.storefront_rounded;
  }
  if (name.contains('教会') || name.contains('神殿') || name.contains('聖堂')) {
    return Icons.church_rounded;
  }
  if (name.contains('ギルド')) return Icons.flag_rounded;
  if (name.contains('港')) return Icons.sailing_rounded;
  if (name.contains('城')) return Icons.castle_rounded;
  if (name.contains('鍛冶') || name.contains('工房')) {
    return Icons.handyman_rounded;
  }
  return Icons.place_rounded;
}

/// できることの名前に合う印。
IconData facilityActionIcon(String action, [String service = '']) {
  if (action.contains('宿泊')) return Icons.bed_rounded;
  if (action.contains('購入')) return Icons.shopping_bag_rounded;
  if (action.contains('売却')) return Icons.sell_rounded;
  if (isExchangeAction(action)) return Icons.swap_horiz_rounded;
  if (action.contains('食')) return Icons.restaurant_rounded;
  if (action.contains('治療') || action.contains('回復')) {
    return Icons.healing_rounded;
  }
  if (action.contains('修理') || action.contains('鍛')) {
    return Icons.build_rounded;
  }
  if (action.contains('採取')) return Icons.eco_rounded;
  if (action.contains('依頼') || action.contains('クエスト')) {
    return Icons.assignment_rounded;
  }
  if (action.contains('移動') || isTravelAction(action)) {
    return Icons.map_rounded;
  }
  // 名前で決まらないものは、中身の種類に合う印にする
  return switch (service) {
    'recovery' || 'treatment' => Icons.healing_rounded,
    'repair' => Icons.build_rounded,
    'shop' => Icons.shopping_bag_rounded,
    'meal' => Icons.restaurant_rounded,
    'gathering' => Icons.eco_rounded,
    'travel' => Icons.map_rounded,
    'quest' => Icons.assignment_rounded,
    _ => Icons.star_rounded,
  };
}

/// 施設と、そこでできること。1列に並べ、行動はボタンにする（宿泊・購入・採取は宣言できる。ほかはまだ押せない）。
class FacilityList extends StatelessWidget {
  const FacilityList({
    super.key,
    required this.facilities,
    required this.town,
    required this.busy,
    required this.onDeclare,
    required this.onInfo,
    required this.foodSets,
    required this.onFoodSets,
  });

  final List<AdventureFacility> facilities;
  final bool town;

  /// 食事のセット効果の全部。1つも届いていなければ、食事のできる施設にもボタンを出さない。
  final List<FoodSet> foodSets;

  /// 食事のセット効果の一覧を開く（null なら押せない）。
  final void Function(String facility)? onFoodSets;

  /// 宣言を進めているあいだ（ボタンを押せない）。
  final bool busy;

  /// 施設の行動を宣言する（null なら押せない）。
  final void Function(String facility, String action)? onDeclare;

  /// 宣言の一覧に無い行動の、説明と行き先を開く。
  final void Function(AdventureFacility facility, String action) onInfo;

  @override
  Widget build(BuildContext context) => AreaCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          icon: town ? Icons.storefront_rounded : Icons.signpost_rounded,
          title: town ? '町の施設' : 'エリアの見どころ',
          trailing: busy ? const BusyMark() : null,
        ),
        for (final f in facilities) ...[
          const SizedBox(height: 8),
          _FacilityTile(
            facility: f,
            onDeclare: busy || onDeclare == null
                ? null
                : (action) => onDeclare!(f.name, action),
            onInfo: (action) => onInfo(f, action),
            hasFoodSets: foodSets.isNotEmpty,
            // この施設の食事も、持っている食べ物も、選べるセット効果が無ければ押せない
            onFoodSets:
                onFoodSets == null || !FoodSet.anyAvailable(foodSets, f.name)
                ? null
                : () => onFoodSets!(f.name),
          ),
        ],
      ],
    ),
  );
}

class _FacilityTile extends StatelessWidget {
  const _FacilityTile({
    required this.facility,
    required this.onDeclare,
    required this.onInfo,
    this.hasFoodSets = false,
    this.onFoodSets,
  });

  final AdventureFacility facility;
  final ValueChanged<String>? onDeclare;
  final ValueChanged<String> onInfo;

  /// 食事のできる施設に「セット効果」を出すか。
  final bool hasFoodSets;

  /// 「セット効果」を押したとき（null なら押せない）。
  final VoidCallback? onFoodSets;

  @override
  Widget build(BuildContext context) => AreaTile(
    icon: facilityIcon(facility.name),
    title: facility.name,
    children: [
      if (facility.actions.isNotEmpty) ...[
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final a in facility.actions)
              AreaActionButton(
                label: a,
                icon: facilityActionIcon(a, facility.serviceOf(a)),
                declarable: facility.offers(a),
                // 行き先を選ぶ行動と、宣言の一覧に無い行動は、説明の窓を開く（読むだけなので、いつでも押せる）
                onTap: facility.declares(a)
                    ? (onDeclare == null ? null : () => onDeclare!(a))
                    : () => onInfo(a),
              ),
            // 食事のできる施設では、セット効果の一覧も開ける
            if (hasFoodSets &&
                facility.actions.any((a) => facility.serviceOf(a) == 'meal'))
              AreaActionButton(
                label: 'セット効果',
                icon: kindStyle(AdventureChoiceKind.foodSet).$2,
                onTap: onDeclare == null ? null : onFoodSets,
              ),
          ],
        ),
      ],
    ],
  );
}

/// 共通商店（町エリアなら何処でも利用できるお店）。ボタンで開くと、店ごとに「購入」を出す。
class CommonShopCard extends StatelessWidget {
  const CommonShopCard({
    super.key,
    required this.facilities,
    required this.open,
    required this.onToggle,
    required this.busy,
    required this.onDeclare,
    required this.onInfo,
  });

  final List<AdventureFacility> facilities;
  final bool open;
  final VoidCallback onToggle;
  final bool busy;
  final void Function(String facility, String action)? onDeclare;
  final void Function(AdventureFacility facility, String action) onInfo;

  @override
  Widget build(BuildContext context) => AreaCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle(icon: Icons.storefront_rounded, title: '共通商店'),
        const SizedBox(height: 4),
        Text(
          '町エリアなら何処でも利用できるお店です。',
          style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
        ),
        const SizedBox(height: 8),
        CommonShopToggle(open: open, onToggle: onToggle),
        if (open)
          for (final f in facilities) ...[
            const SizedBox(height: 8),
            _FacilityTile(
              facility: f,
              onDeclare: busy || onDeclare == null
                  ? null
                  : (action) => onDeclare!(f.name, action),
              onInfo: (action) => onInfo(f, action),
            ),
          ],
      ],
    ),
  );
}

/// 共通商店を開く・閉じるボタン。
class CommonShopToggle extends StatelessWidget {
  const CommonShopToggle({
    super.key,
    required this.open,
    required this.onToggle,
  });

  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: AreaActionButton(
      key: const ValueKey('common-shop-toggle'),
      label: open ? '共通商店を閉じる' : '共通商店を開く',
      icon: open ? Icons.expand_less_rounded : Icons.storefront_rounded,
      tooltip: open ? '共通商店を閉じる' : '共通商店を開く',
      onTap: onToggle,
    ),
  );
}
