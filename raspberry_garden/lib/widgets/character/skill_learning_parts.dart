import 'package:flutter/material.dart';

import '../../models/skill_learning.dart';
import '../../theme/app_theme.dart';
import '../battle/battle_controls.dart';
import '../data/data_text_view.dart';
import '../garden_popup.dart';

/// 分類の札（2列に並べる）。押すと、すぐ下にその分類のスキルを開く・閉じる。
class SkillGroupTile extends StatelessWidget {
  const SkillGroupTile({
    super.key,
    required this.name,
    required this.ready,
    required this.count,
    required this.open,
    required this.onTap,
  });

  final String name;

  /// 今習得できる数と、並べている数。
  final int ready;
  final int count;
  final bool open;
  final VoidCallback onTap;

  /// 「ウォーリアスキル」は、並べると同じ語尾が続くので「ウォーリア」と出す。
  static String shortName(String name) =>
      name.length > 3 && name.endsWith('スキル')
      ? name.substring(0, name.length - 3)
      : name;

  @override
  Widget build(BuildContext context) {
    final some = ready > 0;
    final main = open
        ? AppColors.onAccent
        : some
        ? AppColors.ink
        : AppColors.inkSoft;
    return Semantics(
      container: true,
      button: true,
      expanded: open,
      label: '$name 習得できる$ready／$count',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Ink(
            padding: const EdgeInsets.fromLTRB(12, 9, 6, 9),
            decoration: open
                ? BoxDecoration(
                    gradient: AppColors.gradient,
                    borderRadius: BorderRadius.circular(16),
                  )
                : glassCard(radius: 16, opacity: some ? .94 : .72),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 長い名前は、折り返さずに縮める（2列の高さをそろえる）
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          shortName(name),
                          maxLines: 1,
                          style: TextStyle(
                            color: main,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text.rich(
                        TextSpan(
                          children: [
                            if (some)
                              TextSpan(
                                text: '習得できる $ready',
                                style: TextStyle(
                                  color: open
                                      ? AppColors.onAccent
                                      : AppColors.raspberry,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            TextSpan(text: some ? ' / $count' : '全 $count'),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: open ? AppColors.onAccent : AppColors.inkSoft,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  size: 20,
                  color: open ? AppColors.onAccent : AppColors.inkSoft,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// スキル1つの行。同じ分類の行をつなげて、1枚の紙に見せる（[first]・[last] の角だけ丸くする）。
/// まだ習得できないものは、足りないものを名前の下に出す。
class LearnableSkillRow extends StatelessWidget {
  const LearnableSkillRow({
    super.key,
    required this.skill,
    required this.determination,
    required this.onTap,
    this.learning = false,
    this.first = true,
    this.last = true,
  });

  final LearnableSkill skill;
  final int determination;

  /// 習得を記録しているところか。
  final bool learning;
  final bool first;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = skill;
    final short = s.cost - determination;
    final ready = s.met && short <= 0;
    // 見出しと同じ分類は、もう出ているので繰り返さない
    final categories = [
      for (final c in s.categories)
        if (c != s.group) c,
    ];
    final small = TextStyle(
      color: AppColors.inkSoft,
      fontSize: 11.5,
      height: 1.4,
    );
    final radius = BorderRadius.vertical(
      top: Radius.circular(first ? 16 : 0),
      bottom: Radius.circular(last ? 16 : 0),
    );
    return Material(
      color: AppColors.cream.withValues(alpha: .94),
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Column(
          children: [
            if (!first)
              Divider(
                height: 1,
                thickness: 1,
                indent: 14,
                endIndent: 14,
                color: AppColors.blush.withValues(alpha: .7),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 9, 6, 9),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.name,
                          style: TextStyle(
                            color: ready ? AppColors.ink : AppColors.inkSoft,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (categories.isNotEmpty)
                          Text(categories.join('・'), style: small),
                        for (final c in s.conditions)
                          if (!c.met)
                            Text(
                              '× ${c.text}',
                              style: small.copyWith(color: AppColors.danger),
                            ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _CostChip(
                    skill: s,
                    short: short,
                    ready: ready,
                    learning: learning,
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: ready ? AppColors.raspberry : AppColors.inkSoft,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 消費する決意。クラスなどで変わったときはもとの値を上に、足りないときは足りない数を下に、小さく出す。
class _CostChip extends StatelessWidget {
  const _CostChip({
    required this.skill,
    required this.short,
    required this.ready,
    required this.learning,
  });

  final LearnableSkill skill;

  /// 足りない決意（足りていれば0以下）。
  final int short;
  final bool ready;
  final bool learning;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      if (skill.cost != skill.baseCost)
        Padding(
          padding: const EdgeInsets.only(right: 9),
          child: Text(
            '${skill.baseCost}',
            style: TextStyle(
              color: AppColors.inkSoft,
              fontSize: 11,
              height: 1.2,
              decoration: TextDecoration.lineThrough,
            ),
          ),
        ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          color: ready ? AppColors.blush.withValues(alpha: .55) : null,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: ready
                ? AppColors.raspberry.withValues(alpha: .35)
                : AppColors.inkSoft.withValues(alpha: .3),
          ),
        ),
        child: Text(
          learning
              ? '記録中…'
              : skill.cost == 0
              ? '消費なし'
              : '決意 ${skill.cost}',
          style: TextStyle(
            color: ready ? AppColors.raspberry : AppColors.inkSoft,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      if (short > 0)
        Padding(
          padding: const EdgeInsets.only(right: 9, top: 1),
          child: Text(
            'あと$short',
            style: TextStyle(
              color: AppColors.inkSoft,
              fontSize: 11,
              height: 1.2,
            ),
          ),
        ),
    ],
  );
}

/// スキル1つの窓。説明と、習得すると決意がどうなるかを見てから、一番下のボタンで習得する。
/// 習得を選んだら true で閉じる。条件か決意が足りなければ、ボタンは押せない。
class SkillLearnSheet extends StatefulWidget {
  const SkillLearnSheet({
    super.key,
    required this.all,
    required this.skill,
    required this.load,
    this.enabled = true,
  });

  final SkillLearning all;
  final LearnableSkill skill;

  /// スキルの説明を読む。見つからなければ null。
  final Future<String?> Function(String name) load;

  /// ほかのスキルを記録しているあいだは、押せなくする。
  final bool enabled;

  @override
  State<SkillLearnSheet> createState() => _SkillLearnSheetState();
}

class _SkillLearnSheetState extends State<SkillLearnSheet> {
  late final _text = widget.load(widget.skill.name);

  @override
  Widget build(BuildContext context) {
    final name = widget.skill.name;
    final ready = widget.all.canLearn(widget.skill);
    return SafeArea(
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
            Flexible(
              child: FutureBuilder<String?>(
                future: _text,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return SizedBox(
                      height: 120,
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.raspberry,
                        ),
                      ),
                    );
                  }
                  final text = snap.data;
                  return SingleChildScrollView(
                    child: text == null
                        ? Text(
                            snap.hasError
                                ? '《$name》の説明を読み込めませんでした。'
                                : '《$name》の説明は見つかりませんでした。',
                            style: TextStyle(color: AppColors.inkSoft),
                          )
                        : DataTextView(text: text),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            _Terms(all: widget.all, skill: widget.skill),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: BattlePillButton(
                    label: '習得する',
                    style: 'primary',
                    onTap: ready && widget.enabled
                        ? () => Navigator.of(context).pop(true)
                        : null,
                  ),
                ),
                const SizedBox(width: 10),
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
}

/// 誰の決意がいくつになるか・決意が変わった理由・習得条件。
class _Terms extends StatelessWidget {
  const _Terms({required this.all, required this.skill});

  final SkillLearning all;
  final LearnableSkill skill;

  @override
  Widget build(BuildContext context) {
    final s = skill;
    final left = all.determination - s.cost;
    final soft = TextStyle(color: AppColors.inkSoft, fontSize: 12, height: 1.5);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: glassCard(radius: 16, opacity: .9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              if (all.name.isNotEmpty) '${all.name}の',
              s.cost == 0
                  ? '決意は消費しません'
                  : left < 0
                  ? '決意 ${all.determination}（${s.cost}必要・あと${-left}足りません）'
                  : '決意 ${all.determination} → $left（${s.cost}消費）',
            ].join(),
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          for (final note in s.notes) Text(note, style: soft),
          for (final c in s.conditions)
            Text(
              '${c.met ? '✓' : '×'} ${c.text}',
              style: c.met ? soft : soft.copyWith(color: AppColors.danger),
            ),
          if (s.cost > 0 && all.canLearn(s)) Text('消費した決意は戻りません。', style: soft),
        ],
      ),
    );
  }
}
