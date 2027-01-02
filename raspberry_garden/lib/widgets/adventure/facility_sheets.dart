import 'package:flutter/material.dart';

import '../../models/adventure_status.dart';
import '../../models/area_map.dart';
import '../../theme/app_theme.dart';
import '../area_mini_map.dart';
import '../data/data_card.dart';
import '../garden_popup.dart';
import 'area_parts.dart';
import 'choice_parts.dart';
import 'facility_parts.dart';

/// 施設の手段（お買い物の品・採取の対象）を選ぶ窓。
class FacilityChoiceSheet extends StatelessWidget {
  const FacilityChoiceSheet({
    super.key,
    required this.title,
    required this.choices,
    required this.color,
    required this.icon,
    required this.onChoose,
    this.onInfo,
    this.note = '',
    this.rate = '',
    this.blocked = const [],
  });

  final String title;

  /// 選び方の説明（交換など）。無ければ出さない。
  final String note;

  /// 適用された交換のレートと、その理由。交換でなければ空。
  final String rate;
  final List<AdventureChoice> choices;

  /// 今は選べないもの（名前と理由）。選べるもののあとに並べる。
  final List<(String, String)> blocked;
  final Color color;
  final IconData icon;
  final ValueChanged<AdventureChoice> onChoose;

  /// 詳細を見る（購入・交換の品）。無ければ詳細のボタンを出さない。
  final ValueChanged<AdventureChoice>? onInfo;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: GardenPopup(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.7,
      ),
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(icon: icon, title: title, color: color),
          const SizedBox(height: 8),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                if (rate.isNotEmpty) ...[
                  DataCard(text: rate),
                  const SizedBox(height: 8),
                ],
                if (note.isNotEmpty)
                  Text(
                    note,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: AppColors.inkSoft,
                    ),
                  ),
                for (final c in choices)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: ChoiceTile(
                      choice: c,
                      color: color,
                      icon: icon,
                      onTap: () => onChoose(c),
                      onInfo: onInfo == null ? null : () => onInfo!(c),
                    ),
                  ),
                for (final (name, reason) in blocked)
                  BlockedChoice(name: name, reason: reason),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// 宣言の一覧に無い行動の説明。エリアのデータの文章と、行き先（あれば）を出す。
/// 行き先を選ぶと [AdventureDestination]、「ログで宣言する」を押すと true を返す。
class ActionInfoSheet extends StatelessWidget {
  const ActionInfoSheet({
    super.key,
    required this.facility,
    required this.action,
    required this.detail,
    this.destinations = const [],
    required this.canTravel,
    required this.onChoose,
    this.blockedReason,
    this.progressLabel,
    this.miniMap,
  });

  /// 行き先の小さな地図に使う、世界地図のピン（行き先のまとまりの名前付き）。
  final Future<AreaMapStatus>? miniMap;

  final String facility;
  final String action;
  final AdventureActionDetail? detail;

  /// 今は宣言できない理由。あれば上に出し、「ログで宣言する」は出さない。
  final String? blockedReason;

  /// 先に宣言する進行ロール（押されたら、この名前を返す）。
  final String? progressLabel;

  /// 選べる行き先（エリアのデータと、宣言の一覧の移動を合わせたもの）。
  final List<AdventureDestination> destinations;
  final bool canTravel;
  final ValueChanged<Object> onChoose;

  @override
  Widget build(BuildContext context) {
    final text = detail?.text ?? '';
    return SafeArea(
      child: GardenPopup(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.75,
        ),
        margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle(
              icon: facilityActionIcon(action),
              title: '$facility：$action',
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  if (blockedReason case final reason?) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.raspberry.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        reason,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: AppColors.raspberry,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (text.isNotEmpty)
                    SelectableText(
                      text,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.6,
                        color: AppColors.ink,
                      ),
                    )
                  else if (destinations.isEmpty)
                    Text(
                      'この行動の説明は、まだ届いていません。',
                      style: TextStyle(fontSize: 13, color: AppColors.inkSoft),
                    ),
                  if (destinations.isNotEmpty) ...[
                    if (miniMap case final map?) _miniMap(map),
                    const SizedBox(height: 12),
                    Text(
                      canTravel ? '行き先を選ぶと、移動を宣言します' : '今は移動できません',
                      style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
                    ),
                    for (final d in destinations)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: _DestinationTile(
                          destination: d,
                          onTap: canTravel ? () => onChoose(d) : null,
                        ),
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: blockedReason != null
                  ? _blockedButton(context)
                  : TextButton.icon(
                      onPressed: () => onChoose(true),
                      icon: const Icon(Icons.receipt_long_rounded, size: 18),
                      label: const Text('ログで宣言する'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.raspberry,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// 行き先の小さな地図（ピンの位置が決まっているものだけ）。地図の行き先のピンを押しても選べる。
  Widget _miniMap(Future<AreaMapStatus> map) => FutureBuilder<AreaMapStatus>(
    future: map,
    builder: (context, snap) {
      final status = snap.data;
      if (status == null) return const SizedBox.shrink();
      final mini = AreaMiniMap(
        status: status,
        areas: {for (final d in destinations) d.name}.toList(),
        onTapArea: canTravel
            ? (area) => onChoose(destinations.firstWhere((d) => d.name == area))
            : null,
      );
      if (!mini.hasPins) return const SizedBox.shrink();
      return Padding(padding: const EdgeInsets.only(top: 12), child: mini);
    },
  );

  /// 宣言できないときのボタン：進行ロールがまだなら「進行ロールを宣言する」、ほかは「閉じる」。
  Widget _blockedButton(BuildContext context) {
    final label = progressLabel;
    if (label == null) {
      return TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('閉じる'),
      );
    }
    return FilledButton.icon(
      onPressed: () => onChoose(label),
      icon: const Icon(Icons.directions_walk_rounded, size: 18),
      label: const Text('進行ロールを宣言する'),
      style: FilledButton.styleFrom(backgroundColor: AppColors.raspberry),
    );
  }
}

class _DestinationTile extends StatelessWidget {
  const _DestinationTile({required this.destination, required this.onTap});

  final AdventureDestination destination;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.blush),
        ),
        child: Row(
          children: [
            Icon(
              Icons.map_rounded,
              size: 18,
              color: onTap == null ? AppColors.inkSoft : AppColors.raspberry,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                destination.name,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.ink,
                ),
              ),
            ),
            if (destination.fare.isNotEmpty)
              Text(
                destination.fare,
                style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
              ),
            if (onTap != null)
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppColors.raspberry,
              ),
          ],
        ),
      ),
    ),
  );
}
