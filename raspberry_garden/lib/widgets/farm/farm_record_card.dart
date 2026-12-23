import 'package:flutter/material.dart';

import '../../models/farm_record.dart';
import '../../theme/app_theme.dart';
import '../adventure/area_parts.dart';

/// 農地1か所の記録。まだ何も書いていない農地は、見出しと案内だけにする。
class FarmRecordCard extends StatelessWidget {
  const FarmRecordCard({super.key, required this.record, this.title});

  final FarmRecord record;

  /// 見出し（無ければ農地の名前）。
  final String? title;

  @override
  Widget build(BuildContext context) => AreaCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(icon: Icons.grass_rounded, title: title ?? record.name),
        const SizedBox(height: 4),
        if (record.isEmpty)
          Text(
            'まだ記録がありません',
            style: TextStyle(color: AppColors.inkSoft, fontSize: 12.5),
          )
        else ...[
          _row('納屋', record.barn),
          _row('設置アイテム', record.placed),
          _row('敷地', record.lot, gauge: true),
          _row('栽培スペース', record.crop, gauge: true, contents: record.crops),
          _row(
            '養牧スペース',
            record.pasture,
            gauge: true,
            contents: record.livestock,
          ),
        ],
      ],
    ),
  );

  Widget _row(
    String label,
    String value, {
    bool gauge = false,
    String contents = '',
  }) {
    final ratio = gauge ? _ratio(value) : null;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 96,
                child: Text(
                  label,
                  style: TextStyle(
                    color: AppColors.raspberry,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  value.isEmpty ? '—' : value,
                  style: TextStyle(
                    color: value.isEmpty ? AppColors.inkSoft : AppColors.ink,
                    fontSize: 13.5,
                    fontWeight: gauge ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
            ],
          ),
          if (ratio != null) ...[
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 5,
                color: AppColors.raspberry,
                backgroundColor: AppColors.blush,
              ),
            ),
          ],
          if (contents.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final item in contents.split('\n'))
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.blush),
                    ),
                    child: Text(
                      item,
                      style: TextStyle(color: AppColors.ink, fontSize: 12.5),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// 「2/6」の割合。書かれていない・全体が0のときは null（棒を出さない）。
  static double? _ratio(String space) {
    final parts = space.split('/').map(int.tryParse).toList();
    if (parts case [final used?, final total?] when total > 0) {
      return (used / total).clamp(0, 1).toDouble();
    }
    return null;
  }
}
