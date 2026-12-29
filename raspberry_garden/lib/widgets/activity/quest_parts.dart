import 'package:flutter/material.dart';

import '../../models/activity_state.dart';
import '../../theme/app_theme.dart';
import '../adventure/area_parts.dart';
import '../battle/battle_controls.dart';
import '../data/data_card.dart';
import '../garden_popup.dart';

/// 受注した場所と日時（1行ずつ）。
String _acceptedText(AcceptedQuest quest) => [
  if (quest.place.isNotEmpty) quest.place,
  if (quest.acceptedAt.isNotEmpty) '受注 ${quest.acceptedAt}',
].join('\n');

/// 受注中のクエスト1つ。進み具合を出し、押すと全文の窓を開く。
class QuestTile extends StatelessWidget {
  const QuestTile({super.key, required this.quest, required this.onTap});

  final AcceptedQuest quest;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Ink(
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        decoration: glassCard(radius: 16, opacity: .86),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    quest.title,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  if (_acceptedText(quest) case final text
                      when text.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      text,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: AppColors.inkSoft,
                      ),
                    ),
                  ],
                  QuestProgressView(quest: quest),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, color: AppColors.raspberry),
          ],
        ),
      ),
    ),
  );
}

/// クエストの進み具合（討伐した数・納品するものの数）と、報酬を受け取れる場所。数えていない依頼内容があれば、そのことも書く。
class QuestProgressView extends StatelessWidget {
  const QuestProgressView({super.key, required this.quest});

  final AcceptedQuest quest;

  @override
  Widget build(BuildContext context) {
    final soft = TextStyle(fontSize: 12, height: 1.4, color: AppColors.inkSoft);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final p in quest.progress) ...[
          const SizedBox(height: 8),
          Text(
            p.label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.ink,
            ),
          ),
          for (final (i, done) in p.each(quest.count).indexed)
            _ProgressBar(
              name: quest.count > 1 ? '${i + 1}個目' : '',
              label: p.label,
              done: done,
              need: p.need,
            ),
          if (p.detail.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(p.detail, style: soft),
          ],
        ],
        if (quest.note.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(quest.note, style: soft),
        ],
        if (quest.reward.isNotEmpty) ...[
          const SizedBox(height: 6),
          if (quest.ready)
            _ReadyNote(text: quest.reward)
          else
            Text(quest.reward, style: soft),
        ],
      ],
    );
  }
}

/// 達成していて、報酬を受け取れることの知らせ。
class _ReadyNote extends StatelessWidget {
  const _ReadyNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: AppColors.blush.withValues(alpha: .45),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.raspberry.withValues(alpha: .45)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.redeem_rounded, size: 18, color: AppColors.raspberry),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
        ),
      ],
    ),
  );
}

/// 「1個目 ━━━── 1/2」。そろったら、しるしを付ける。
class _ProgressBar extends StatelessWidget {
  const _ProgressBar({
    required this.name,
    required this.label,
    required this.done,
    required this.need,
  });

  final String name;
  final String label;
  final int done;
  final int need;

  @override
  Widget build(BuildContext context) {
    final full = done >= need;
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '$label $name $done／$need',
      child: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          children: [
            if (name.isNotEmpty) ...[
              Text(
                name,
                style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: need <= 0 ? 1 : (done / need).clamp(0, 1).toDouble(),
                  minHeight: 7,
                  color: AppColors.raspberry,
                  backgroundColor: AppColors.blush.withValues(alpha: .6),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$done/$need',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppColors.raspberry,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              full
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 16,
              color: full
                  ? AppColors.raspberry
                  : AppColors.inkSoft.withValues(alpha: .5),
            ),
          ],
        ),
      ),
    );
  }
}

/// 受注中のクエストの窓。進み具合と、クエストの全文を飾って出し、放棄もできる。
class QuestSheet extends StatelessWidget {
  const QuestSheet({super.key, required this.quest, required this.onAbandon});

  final AcceptedQuest quest;

  /// 放棄を選んだとき。null なら、放棄のボタンを出さない。
  final VoidCallback? onAbandon;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: GardenPopup(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(icon: Icons.assignment_rounded, title: quest.title),
          const SizedBox(height: 8),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              children: [
                if (_acceptedText(quest) case final text when text.isNotEmpty)
                  Text(
                    text,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: AppColors.inkSoft,
                    ),
                  ),
                QuestProgressView(quest: quest),
                const SizedBox(height: 10),
                if (quest.text.isEmpty)
                  Text(
                    'このクエストの内容は、まだ登録されていません',
                    style: TextStyle(fontSize: 13, color: AppColors.ink),
                  )
                else
                  DataCard(text: quest.text),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (onAbandon != null) ...[
                Expanded(
                  child: BattlePillButton(
                    label: '放棄する',
                    style: 'danger',
                    onTap: onAbandon,
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: BattlePillButton(
                  label: '閉じる',
                  style: 'secondary',
                  onTap: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
