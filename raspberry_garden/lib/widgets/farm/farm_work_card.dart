import 'package:flutter/material.dart';

import '../../models/farm_work.dart';
import '../../theme/app_theme.dart';
import '../adventure/area_parts.dart';

/// 農地の作業の一覧。アイテムごとに、できる行動を札で並べる。
/// 今できない行動も薄く出し、押すと理由と条件を見せる。
class FarmWorkCard extends StatelessWidget {
  const FarmWorkCard({
    super.key,
    required this.works,
    required this.busy,
    required this.onWork,
  });

  final List<FarmWork> works;
  final bool busy;
  final ValueChanged<FarmWork> onWork;

  @override
  Widget build(BuildContext context) => AreaCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle(icon: Icons.spa_rounded, title: '農地の作業'),
        ..._section('農地にあるもの', works.where((w) => !w.owned)),
        ..._section('所有しているもの', works.where((w) => w.owned)),
      ],
    ),
  );

  List<Widget> _section(String title, Iterable<FarmWork> works) {
    final groups = <(String, String), List<FarmWork>>{};
    for (final w in works) {
      (groups[(w.item, w.notes)] ??= []).add(w);
    }
    if (groups.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Text(
          title,
          style: TextStyle(
            color: AppColors.raspberry,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      for (final group in groups.values)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: AreaTile(
            icon: title == '農地にあるもの'
                ? Icons.grass_rounded
                : Icons.backpack_rounded,
            title: '${group.first.item}×${group.first.held}',
            children: [
              if (group.first.notes.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 36),
                  child: Text(
                    group.first.notes,
                    style: TextStyle(color: AppColors.inkSoft, fontSize: 11.5),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(left: 36, top: 6),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final w in group)
                      if (w.action.isEmpty)
                        Text(
                          w.refusal,
                          style: TextStyle(
                            color: AppColors.inkSoft,
                            fontSize: 12,
                          ),
                        )
                      else
                        _WorkChip(
                          work: w,
                          onTap: busy ? null : () => onWork(w),
                        ),
                  ],
                ),
              ),
            ],
          ),
        ),
    ];
  }
}

class _WorkChip extends StatelessWidget {
  const _WorkChip({required this.work, required this.onTap});

  final FarmWork work;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          gradient: work.possible ? AppColors.gradient : null,
          color: work.possible ? null : AppColors.blush.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          work.action,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.bold,
            color: work.possible ? AppColors.onAccent : AppColors.inkSoft,
          ),
        ),
      ),
    ),
  );
}

/// 作業の条件と効果を見せ、数と使う食べ物などを選んでもらう。やめた・できないときは null。
Future<({int count, String feed, String reroll})?> showFarmWorkDialog(
  BuildContext context,
  FarmWork work,
) => showDialog<({int count, String feed, String reroll})>(
  context: context,
  builder: (_) => _FarmWorkDialog(work: work),
);

class _FarmWorkDialog extends StatefulWidget {
  const _FarmWorkDialog({required this.work});

  final FarmWork work;

  @override
  State<_FarmWorkDialog> createState() => _FarmWorkDialogState();
}

class _FarmWorkDialogState extends State<_FarmWorkDialog> {
  int _count = 1;
  String? _feed;

  /// 失敗したときに使う振り直しのアイテム（使わないなら空）。
  String _reroll = '';

  FarmWork get _work => widget.work;

  /// 選んでいる数に足りる、使えるもの。
  List<({String name, int count})> get _feeds => _work.feedsFor(_count);

  void _setCount(int count) => setState(() {
    _count = count.clamp(1, _work.max);
    if (!_feeds.any((f) => f.name == _feed)) _feed = null;
  });

  @override
  Widget build(BuildContext context) {
    final needsFeed = _work.feedCategory.isNotEmpty;
    return AlertDialog(
      title: Text('${_work.item}：${_work.action}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_work.refusal.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  _work.refusal,
                  style: TextStyle(
                    color: AppColors.danger,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            Text(
              _work.detail,
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 12.5,
                height: 1.5,
              ),
            ),
            if (_work.possible) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  const Text('数'),
                  IconButton(
                    tooltip: '減らす',
                    onPressed: _count > 1 ? () => _setCount(_count - 1) : null,
                    icon: const Icon(Icons.remove_circle_outline_rounded),
                  ),
                  Text(
                    '$_count／${_work.max}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    tooltip: '増やす',
                    onPressed: _count < _work.max
                        ? () => _setCount(_count + 1)
                        : null,
                    icon: const Icon(Icons.add_circle_outline_rounded),
                  ),
                  if (_work.max > 2)
                    TextButton(
                      onPressed: () => _setCount(_work.max),
                      child: const Text('最大'),
                    ),
                ],
              ),
              if (needsFeed) ...[
                Text(
                  '使う〈${_work.feedCategory}〉（${_work.feedCount * _count}つ使います）',
                  style: TextStyle(color: AppColors.ink, fontSize: 12.5),
                ),
                const SizedBox(height: 6),
                if (_feeds.isEmpty)
                  Text(
                    'この数に足りるものを所有していません。',
                    style: TextStyle(color: AppColors.danger, fontSize: 12.5),
                  )
                else
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final f in _feeds)
                        ChoiceChip(
                          label: Text('${f.name}×${f.count}'),
                          selected: f.name == _feed,
                          onSelected: (_) => setState(() => _feed = f.name),
                        ),
                    ],
                  ),
              ],
              if (_work.rerolls.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  '通常の失敗をしたとき、アイテムを1つ使って振り直しますか？',
                  style: TextStyle(color: AppColors.ink, fontSize: 12.5),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final r in [(name: '', count: 0), ..._work.rerolls])
                      ChoiceChip(
                        label: Text(r.name.isEmpty ? '使わない' : r.name),
                        selected: r.name == _reroll,
                        onSelected: (_) => setState(() => _reroll = r.name),
                      ),
                  ],
                ),
                for (final r in _work.rerolls)
                  if (r.name == _reroll)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        '【今持っている数 → 予定の数】\n'
                        '${r.name}　${r.count} → '
                        '${(r.count - _count).clamp(0, r.count)}〜${r.count}'
                        '（失敗した数だけ使います）',
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 12.5,
                          height: 1.5,
                        ),
                      ),
                    ),
              ],
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(_work.possible ? 'やめる' : '閉じる'),
        ),
        if (_work.possible)
          TextButton(
            onPressed: needsFeed && _feed == null
                ? null
                : () => Navigator.of(
                    context,
                  ).pop((count: _count, feed: _feed ?? '', reroll: _reroll)),
            style: TextButton.styleFrom(foregroundColor: AppColors.raspberry),
            child: Text('${_work.action}を行う'),
          ),
      ],
    );
  }
}
