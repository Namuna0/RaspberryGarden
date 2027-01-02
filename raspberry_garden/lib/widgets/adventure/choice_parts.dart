import 'package:flutter/material.dart';

import '../../models/adventure_status.dart';
import '../../theme/app_theme.dart';
import 'food_set_sheet.dart';

/// 種類ごとの色と印。
(Color, IconData, String) kindStyle(AdventureChoiceKind kind) => switch (kind) {
  AdventureChoiceKind.lodging => (
    const Color(0xFFA98BE6),
    Icons.bed_rounded,
    'ゆっくり休んで、HP・SP・SAN・MPを全回復',
  ),
  AdventureChoiceKind.shop => (
    const Color(0xFFF59A6B),
    Icons.shopping_bag_rounded,
    'お買い物',
  ),
  AdventureChoiceKind.progress => (
    const Color(0xFF4FBF9C),
    Icons.explore_rounded,
    '先へ進む',
  ),
  AdventureChoiceKind.travel => (
    const Color(0xFF3FA7C9),
    Icons.map_rounded,
    'ほかのエリアへ移る',
  ),
  AdventureChoiceKind.gathering => (
    const Color(0xFF7CB956),
    Icons.eco_rounded,
    '素材を集める',
  ),
  AdventureChoiceKind.capture => (
    const Color(0xFF5FA6E8),
    Icons.pets_rounded,
    'エネミーを捕まえる',
  ),
  AdventureChoiceKind.quest => (
    const Color(0xFFC58A2B),
    Icons.assignment_rounded,
    'クエスト',
  ),
  AdventureChoiceKind.skill => (
    AppColors.raspberry,
    Icons.auto_awesome_rounded,
    '戦闘の外で使えるスキル',
  ),
  AdventureChoiceKind.item => (
    const Color(0xFFD08A3C),
    Icons.backpack_rounded,
    '持っているアイテムを使う',
  ),
  AdventureChoiceKind.recipe => (
    const Color(0xFFB07A52),
    Icons.menu_book_rounded,
    'レシピ書を開いて、作るものを選ぶ',
  ),
  AdventureChoiceKind.foodSet => (
    foodSetColor,
    Icons.bakery_dining_rounded,
    '食べ物をまとめて食べる（1日1回）',
  ),
};

/// 施設の行動の中身の種類に当たる、宣言の手段の種類。
AdventureChoiceKind serviceKind(String service) => switch (service) {
  'recovery' => AdventureChoiceKind.lodging,
  'shop' || 'repair' || 'treatment' || 'meal' => AdventureChoiceKind.shop,
  'gathering' => AdventureChoiceKind.gathering,
  'quest' => AdventureChoiceKind.quest,
  _ => AdventureChoiceKind.skill,
};

/// 種類ごとの、一覧の窓の見出しと案内（入口のボタンの名前にも使う）。
(String, String) listTexts(AdventureChoiceKind kind) => switch (kind) {
  AdventureChoiceKind.item => ('アイテムを宣言', '使用するアイテムを選択してください。'),
  AdventureChoiceKind.recipe => ('レシピを宣言', '使用するレシピ書を選択してください。'),
  _ => ('スキルを宣言', '使用するスキルを選択してください。'),
};

class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.choice,
    this.caption = '',
    this.empty = false,
    required Color color,
    required this.icon,
    required this.onTap,
    this.onInfo,
  }) : color = empty ? const Color(0xFFB8A9AF) : color;

  final AdventureChoice choice;

  /// 中に宣言できるものが1つも無い入口か（色を落として、押せないことを見せる）。
  final bool empty;

  /// 名前の下に小さく出す説明（種類・使える数など）。
  final String caption;
  final Color color;
  final IconData icon;
  final VoidCallback? onTap;

  /// 詳細を見る。無ければボタンを出さない。
  final VoidCallback? onInfo;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: empty ? 0.5 : 1),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [color.withValues(alpha: 0.55), color],
                  ),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 18, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      choice.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: empty ? AppColors.inkSoft : AppColors.ink,
                      ),
                    ),
                    if (caption.isNotEmpty)
                      Text(
                        caption,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.inkSoft,
                        ),
                      ),
                    if (choice.paysItem) ...[
                      const SizedBox(height: 4),
                      _PriceTag(choice: choice),
                    ],
                  ],
                ),
              ),
              if (choice.price != null && !choice.paysItem) ...[
                const SizedBox(width: 8),
                _PriceTag(choice: choice),
              ],
              if (onInfo != null)
                IconButton(
                  tooltip: '詳細を見る',
                  visualDensity: VisualDensity.compact,
                  onPressed: onInfo,
                  icon: Icon(Icons.info_outline_rounded, color: color),
                )
              else if (!empty) ...[
                const SizedBox(width: 4),
                Icon(Icons.chevron_right_rounded, color: color),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 手段の料金の札。アイテムで払う対価は名前が長いので、折り返せるようにする。
class _PriceTag extends StatelessWidget {
  const _PriceTag({required this.choice});

  final AdventureChoice choice;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF3D6),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.toll_rounded, size: 13, color: Color(0xFFD9A021)),
        const SizedBox(width: 3),
        Flexible(
          child: Text(
            '${choice.price} ${choice.unit}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Color(0xFFB07A12),
            ),
          ),
        ),
      ],
    ),
  );
}

/// 今は宣言できないもの1つ（名前と理由）。[onTap] があれば「クエストの全文を見る」を出す。
class BlockedChoice extends StatelessWidget {
  const BlockedChoice({
    super.key,
    required this.name,
    required this.reason,
    this.onTap,
  });

  final String name;
  final String reason;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: AppColors.inkSoft,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          reason,
          style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.inkSoft),
        ),
        if (onTap != null)
          TextButton(
            onPressed: onTap,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.raspberry,
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 32),
              visualDensity: VisualDensity.compact,
            ),
            child: const Text('クエストの全文を見る', style: TextStyle(fontSize: 12)),
          ),
      ],
    ),
  );
}
