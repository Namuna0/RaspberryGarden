import 'package:flutter/material.dart';

import '../../models/skill_learning.dart';
import '../../theme/app_theme.dart';
import '../battle/battle_controls.dart';
import '../data/data_text_view.dart';
import '../garden_popup.dart';

/// 大分類の札（一般・戦士・射手…）。5つずつ並べて、選んでいるものを塗る。
class LearnKindTabs extends StatelessWidget {
  const LearnKindTabs({
    super.key,
    required this.kinds,
    required this.selected,
    required this.has,
    required this.onSelect,
  });

  final List<String> kinds;
  final String selected;

  /// 中身があるか（絞り込みで空になる札は薄くする）。
  final bool Function(String kind) has;
  final ValueChanged<String> onSelect;

  static const _columns = 5;
  static const _gap = 6.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = box.maxWidth > 700 ? kinds.length : _columns;
      // 段ごとに幅いっぱいに広げる（下の段は数が少ないので、長い名前も読める大きさになる）
      return Column(
        children: [
          for (var i = 0; i < kinds.length; i += columns)
            Padding(
              padding: EdgeInsets.only(top: i > 0 ? _gap : 0),
              child: Row(
                spacing: _gap,
                children: [
                  for (final k in kinds.skip(i).take(columns))
                    Expanded(child: _tab(k)),
                ],
              ),
            ),
        ],
      );
    },
  );

  Widget _tab(String kind) {
    final on = kind == selected;
    final radius = BorderRadius.circular(12);
    return Semantics(
      container: true,
      button: true,
      selected: on,
      child: Opacity(
        opacity: on || has(kind) ? 1 : .55,
        child: Material(
          type: MaterialType.transparency,
          child: Ink(
            height: 38,
            decoration: BoxDecoration(
              gradient: on ? AppColors.gradient : null,
              color: on ? null : AppColors.cream,
              borderRadius: radius,
              border: on
                  ? null
                  : Border.all(color: AppColors.blush, width: 1.5),
            ),
            child: InkWell(
              borderRadius: radius,
              onTap: () => onSelect(kind),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Center(
                  // 長い名前は、折り返さずに縮める
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      kind,
                      maxLines: 1,
                      style: TextStyle(
                        color: on ? AppColors.onAccent : AppColors.raspberry,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ランクの区切り。背景の模様の上でも読めるように、文字は紙の札に載せる。
class LearnRankHeading extends StatelessWidget {
  const LearnRankHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 8),
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.cream,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: AppColors.raspberry.withValues(alpha: .4),
            ),
          ),
          child: Text(
            text,
            style: TextStyle(
              color: AppColors.raspberry,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            height: 1.5,
            color: AppColors.raspberry.withValues(alpha: .3),
          ),
        ),
      ],
    ),
  );
}

/// 1枚の紙の一部。上から順に重ねて、[first]・[last] の角だけ丸くする（件数が多いので、見えている行だけを組み立てる）。
class _Paper extends StatelessWidget {
  const _Paper({
    required this.first,
    required this.last,
    required this.onTap,
    required this.child,
    this.color,
  });

  final bool first;
  final bool last;
  final VoidCallback onTap;
  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.vertical(
      top: Radius.circular(first ? 16 : 0),
      bottom: Radius.circular(last ? 16 : 0),
    );
    return Material(
      color: color ?? AppColors.cream,
      borderRadius: radius,
      child: InkWell(borderRadius: radius, onTap: onTap, child: child),
    );
  }
}

/// クラス1つ（か、共通スキルなどの見出し1つ）の行。押すと、すぐ下にその中身を開く・閉じる。
class LearnSectionHeader extends StatelessWidget {
  const LearnSectionHeader({
    super.key,
    required this.all,
    required this.section,
    required this.open,
    required this.onTap,
  });

  final SkillLearning all;
  final LearnSection section;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final entry = section.entry;
    final ready = section.skills.where(all.canLearn).length;
    final small = TextStyle(color: AppColors.inkSoft, fontSize: 12);
    return Semantics(
      expanded: open,
      child: _Paper(
        first: true,
        last: !open,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      section.name,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 16,
                        height: 1.3,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text.rich(
                      TextSpan(
                        children: section.skills.isEmpty
                            ? const [TextSpan(text: '残りのスキルなし')]
                            : [
                                TextSpan(text: 'スキル ${section.skills.length}'),
                                if (ready > 0)
                                  TextSpan(
                                    text: '　今習得できる $ready',
                                    style: TextStyle(
                                      color: AppColors.raspberry,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                              ],
                      ),
                      style: small,
                    ),
                  ],
                ),
              ),
              if (entry != null) ...[
                const SizedBox(width: 8),
                _CostChip(all: all, entry: entry),
              ],
              const SizedBox(width: 4),
              Icon(
                open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                size: 24,
                color: AppColors.raspberry,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 習得するもの1つの行（クラスそのものか、スキル）。押すと、説明を見て習得する窓を開く。
/// まだ習得できないものは、足りないものを名前の下に出す。
class LearnEntryRow extends StatelessWidget {
  const LearnEntryRow({
    super.key,
    required this.all,
    required this.entry,
    required this.onTap,
    this.learning = false,
    this.first = false,
    this.last = false,
  });

  final SkillLearning all;
  final LearnEntry entry;

  /// 習得を記録しているところか。
  final bool learning;
  final bool first;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final ready = all.canLearn(e);
    // 見出しと同じ分類は、もう出ているので繰り返さない
    final categories = [
      if (!e.isClass)
        for (final c in e.categories)
          if (c != e.group) c,
    ];
    final small = TextStyle(
      color: AppColors.inkSoft,
      fontSize: 11.5,
      height: 1.4,
    );
    return _Paper(
      first: first,
      last: last,
      onTap: onTap,
      // クラスそのものの行は、スキルの行と見分けられるように色を敷く
      color: e.isClass
          ? Color.alphaBlend(
              AppColors.blush.withValues(alpha: .45),
              AppColors.cream,
            )
          : null,
      child: Column(
        children: [
          if (!first)
            Divider(
              height: 1,
              thickness: 1,
              color: AppColors.blush.withValues(alpha: .8),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 9, 8, 9),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        !e.isClass
                            ? e.name
                            : e.learned
                            ? 'クラス《${e.name}》の説明'
                            : 'クラス《${e.name}》を習得',
                        style: TextStyle(
                          color: ready || e.learned
                              ? AppColors.ink
                              : AppColors.inkSoft,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (categories.isNotEmpty)
                        Text(categories.join('・'), style: small),
                      if (!e.learned)
                        for (final c in e.conditions)
                          if (!c.met)
                            Text(
                              '× ${c.text}',
                              style: small.copyWith(color: AppColors.danger),
                            ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _CostChip(all: all, entry: e, learning: learning),
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 24,
                  color: ready ? AppColors.raspberry : AppColors.inkSoft,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 消費する決意。クラスなどで変わったときはもとの値を上に、足りないときは足りない数を下に、小さく出す。
class _CostChip extends StatelessWidget {
  const _CostChip({
    required this.all,
    required this.entry,
    this.learning = false,
  });

  final SkillLearning all;
  final LearnEntry entry;
  final bool learning;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final ready = all.canLearn(e);
    final short = e.cost - all.determination;
    final note = TextStyle(color: AppColors.inkSoft, fontSize: 11, height: 1.2);
    // 決意で習得しないクラス（作成のときだけのものなど）に「消費なし」と出さない
    final text = learning
        ? '記録中…'
        : e.learned
        ? '習得済み'
        : e.cost > 0
        ? '決意 ${e.cost}'
        : e.met
        ? '消費なし'
        : '習得不可';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (!e.learned && e.cost != e.baseCost)
          Padding(
            padding: const EdgeInsets.only(right: 9),
            child: Text(
              '${e.baseCost}',
              style: note.copyWith(decoration: TextDecoration.lineThrough),
            ),
          ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(
            color: e.learned
                ? AppColors.raspberry
                : ready
                ? AppColors.blush.withValues(alpha: .55)
                : null,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: e.learned || ready
                  ? AppColors.raspberry.withValues(alpha: .35)
                  : AppColors.inkSoft.withValues(alpha: .3),
            ),
          ),
          child: Text(
            text,
            style: TextStyle(
              color: e.learned
                  ? AppColors.onAccent
                  : ready
                  ? AppColors.raspberry
                  : AppColors.inkSoft,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        if (!e.learned && short > 0)
          Padding(
            padding: const EdgeInsets.only(right: 9, top: 1),
            child: Text('あと$short', style: note),
          ),
      ],
    );
  }
}

/// スキルかクラス1つの窓。説明と、習得すると決意がどうなるかを見てから、一番下のボタンで習得する。
/// 習得を選んだら true で閉じる。条件か決意が足りなければ、ボタンは押せない。
class SkillLearnSheet extends StatefulWidget {
  const SkillLearnSheet({
    super.key,
    required this.all,
    required this.entry,
    required this.load,
    this.enabled = true,
  });

  final SkillLearning all;
  final LearnEntry entry;

  /// 説明を読む。見つからなければ null。
  final Future<String?> Function(String name) load;

  /// ほかのものを記録しているあいだは、押せなくする。
  final bool enabled;

  @override
  State<SkillLearnSheet> createState() => _SkillLearnSheetState();
}

class _SkillLearnSheetState extends State<SkillLearnSheet> {
  late final _text = widget.load(widget.entry.name);

  @override
  Widget build(BuildContext context) {
    final name = widget.entry.name;
    final ready = widget.all.canLearn(widget.entry);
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
            _Terms(all: widget.all, entry: widget.entry),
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

/// 誰の決意がいくつになるか・決意が変わった理由・習得条件・もらえるアイテム。
class _Terms extends StatelessWidget {
  const _Terms({required this.all, required this.entry});

  final SkillLearning all;
  final LearnEntry entry;

  @override
  Widget build(BuildContext context) {
    final s = entry;
    final left = all.determination - s.cost;
    final who = all.name.isEmpty ? '' : '${all.name}の';
    final soft = TextStyle(color: AppColors.inkSoft, fontSize: 12, height: 1.5);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: glassCard(radius: 16, opacity: .9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.learned
                ? '習得済みのクラスです'
                : s.cost == 0
                ? (s.met ? '$who決意は消費しません' : '決意では習得できません')
                : left < 0
                ? '$who決意 ${all.determination}（${s.cost}必要・あと${-left}足りません）'
                : '$who決意 ${all.determination} → $left（${s.cost}消費）',
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (!s.learned) ...[
            for (final note in s.notes) Text(note, style: soft),
            for (final c in s.conditions)
              Text(
                '${c.met ? '✓' : '×'} ${c.text}',
                style: c.met ? soft : soft.copyWith(color: AppColors.danger),
              ),
            for (final item in s.items)
              Text('習得すると《$item》を取得します。', style: soft),
          ],
          if (s.isClass) Text('クラス能力値は、ステータスで設定クラスに選ぶと反映されます。', style: soft),
          if (s.cost > 0 && all.canLearn(s)) Text('消費した決意は戻りません。', style: soft),
        ],
      ),
    );
  }
}
