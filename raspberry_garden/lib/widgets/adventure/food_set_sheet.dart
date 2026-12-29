import 'package:flutter/material.dart';

import '../../models/adventure_status.dart';
import '../../theme/app_theme.dart';
import '../garden_popup.dart';

/// 食事のセット効果の色。
const foodSetColor = Color(0xFFD9774F);

/// 食事セット効果の内容一覧を、下から出す窓で見せる。選んだものを返す（やめたら null）。
/// [facility] があれば、その施設の食事のセット効果を先に出し、続けて持っている食べ物で受けるものを出す。
Future<FoodSet?> showFoodSets(
  BuildContext context,
  List<FoodSet> sets, {
  String facility = '',
}) => showModalBottomSheet<FoodSet>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  builder: (sheetContext) => SafeArea(
    child: GardenPopup(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(sheetContext).size.height * 0.85,
      ),
      margin: const EdgeInsets.all(8),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'セット効果',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '決まった種類の食べ物をまとめて食べると、追加の効果を受けられます。\n'
              '1日に1回まで。翌日の午前6時まで続きます。',
              style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
            ),
            for (final (title, note, group) in [
              if (facility.isNotEmpty)
                (
                  '$facilityの食事',
                  '料理を1品ずつ選び、代金を支払います。',
                  [
                    for (final s in sets)
                      if (s.facility == facility) s,
                  ],
                ),
              (
                '持っている食べ物',
                '食べ物は消費し、それぞれの効果も受けます。',
                [
                  for (final s in sets)
                    if (s.facility.isEmpty) s,
                ],
              ),
            ])
              if (group.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: foodSetColor,
                  ),
                ),
                Text(
                  note,
                  style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
                ),
                for (final set in group) ...[
                  const SizedBox(height: 8),
                  _FoodSetTile(
                    set: set,
                    onTap: set.available
                        ? () => Navigator.of(sheetContext).pop(set)
                        : null,
                  ),
                ],
              ],
          ],
        ),
      ),
    ),
  ),
);

/// セット効果1つ：名前・必要な食べ物・効果と、今は選べない理由。
class _FoodSetTile extends StatelessWidget {
  const _FoodSetTile({required this.set, required this.onTap});

  final FoodSet set;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = set.available ? foodSetColor : AppColors.inkSoft;
    Widget line(String head, String text) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$head　',
              style: TextStyle(color: color, fontWeight: FontWeight.bold),
            ),
            TextSpan(text: text),
          ],
        ),
        style: TextStyle(fontSize: 12.5, color: AppColors.ink),
      ),
    );
    return Material(
      color: Colors.white.withValues(alpha: set.available ? 1 : 0.6),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '《${set.name}》',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: set.available ? AppColors.ink : color,
                      ),
                    ),
                    line('食べ物', set.requirement),
                    line('効果', set.effect),
                    if (!set.available)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          set.reason,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.raspberry,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (onTap != null)
                const Icon(Icons.chevron_right_rounded, color: foodSetColor),
            ],
          ),
        ),
      ),
    );
  }
}
