import 'package:flutter/material.dart';

import '../../models/sale.dart';
import '../../theme/app_theme.dart';
import '../garden_popup.dart';

/// 所有品から、売るものと数を選ぶ窓。選んだもの（名前 → 数）を返す（やめたら null）。
/// [onInfo] は、品のデータを見せる（名前を押したとき）。
Future<Map<String, int>?> showSaleSheet(
  BuildContext context,
  SaleOffer offer, {
  void Function(BuildContext context, String name)? onInfo,
}) => showModalBottomSheet<Map<String, int>>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  builder: (sheetContext) => SafeArea(
    child: Padding(
      // 名前で探すあいだ、キーボードに隠れないように
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
      ),
      child: GardenPopup(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.88,
        ),
        margin: const EdgeInsets.all(8),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: _SaleSheet(offer: offer, onInfo: onInfo),
      ),
    ),
  ),
);

class _SaleSheet extends StatefulWidget {
  const _SaleSheet({required this.offer, this.onInfo});

  final SaleOffer offer;
  final void Function(BuildContext context, String name)? onInfo;

  @override
  State<_SaleSheet> createState() => _SaleSheetState();
}

class _SaleSheetState extends State<_SaleSheet> {
  final Map<String, int> _counts = {};
  String _query = '';
  bool _showUnsold = false;

  void _set(SaleGood good, int count) => setState(() {
    if (count <= 0) {
      _counts.remove(good.name);
    } else {
      _counts[good.name] = count > good.max ? good.max : count;
    }
  });

  @override
  Widget build(BuildContext context) {
    final offer = widget.offer;
    final found = [
      for (final g in offer.goods)
        if (_query.isEmpty || g.name.contains(_query)) g,
    ];
    final sold = [
      for (final g in found)
        if (g.max > 0) g,
    ];
    final unsold = [
      for (final g in found)
        if (g.max <= 0) g,
    ];
    final full = _counts.length >= offer.maxKinds;
    final soft = TextStyle(fontSize: 12, color: AppColors.inkSoft);
    // 売れるものはリストごとに並べ、売れないものは開いたときだけ、理由つきで出す
    final rows = <Widget>[
      for (final (i, g) in sold.indexed) ...[
        if (i == 0 || sold[i - 1].list != g.list) _heading(g.list),
        _SaleTile(
          key: ValueKey('sale-${g.name}'),
          good: g,
          count: _counts[g.name] ?? 0,
          locked: full && !_counts.containsKey(g.name),
          onCount: (count) => _set(g, count),
          onInfo: widget.onInfo == null
              ? null
              : () => widget.onInfo!(context, g.name),
        ),
      ],
      if (sold.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: Text(
            _query.isEmpty ? '売れるものを所有していません。' : '「$_query」の付く、売れるものはありません。',
            textAlign: TextAlign.center,
            style: soft,
          ),
        ),
      if (unsold.isNotEmpty) ...[
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => setState(() => _showUnsold = !_showUnsold),
          icon: Icon(
            _showUnsold ? Icons.expand_less_rounded : Icons.expand_more_rounded,
            size: 18,
          ),
          label: Text('売れないもの（${unsold.length}）'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.inkSoft,
            side: BorderSide(color: AppColors.blush),
          ),
        ),
        if (_showUnsold)
          for (final g in unsold)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
              child: Text('${g.name}（${g.heldText}）\n${g.reason}', style: soft),
            ),
      ],
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '所有品を売る',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          ['価値と同じ値段で売れます。', if (offer.note.isNotEmpty) offer.note].join('\n'),
          style: soft,
        ),
        if (offer.goods.length > 8) ...[
          const SizedBox(height: 10),
          TextField(
            onChanged: (text) => setState(() => _query = text.trim()),
            style: TextStyle(fontSize: 14, color: AppColors.ink),
            decoration: InputDecoration(
              hintText: '名前で探す',
              hintStyle: TextStyle(color: AppColors.inkSoft, fontSize: 14),
              isDense: true,
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.7),
              contentPadding: const EdgeInsets.symmetric(vertical: 11),
              prefixIcon: Icon(
                Icons.search_rounded,
                color: AppColors.inkSoft,
                size: 20,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],
        const SizedBox(height: 4),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 4),
            children: rows,
          ),
        ),
        if (full)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('一度に売れるのは${offer.maxKinds}種類までです。', style: soft),
          ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '合計（${_counts.length}種類）\n', style: soft),
                    TextSpan(text: '${offer.total(_counts)}ジルダ'),
                  ],
                ),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.ink,
                ),
              ),
            ),
            FilledButton(
              onPressed: _counts.isEmpty
                  ? null
                  : () => Navigator.of(context).pop(Map.of(_counts)),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 26,
                  vertical: 14,
                ),
              ),
              child: const Text('売る'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _heading(String list) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
    child: Text(
      list,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.bold,
        color: AppColors.raspberry,
      ),
    ),
  );
}

/// 売れる所有品1つ：名前・値段・持っている数と、売る数の増減。
class _SaleTile extends StatelessWidget {
  const _SaleTile({
    super.key,
    required this.good,
    required this.count,
    required this.locked,
    required this.onCount,
    required this.onInfo,
  });

  final SaleGood good;
  final int count;

  /// もう種類を増やせない。
  final bool locked;
  final ValueChanged<int> onCount;
  final VoidCallback? onInfo;

  @override
  Widget build(BuildContext context) {
    final more = !locked && count < good.max;
    Widget button(IconData icon, String tip, VoidCallback? onPressed) =>
        IconButton(
          tooltip: tip,
          onPressed: onPressed,
          icon: Icon(icon),
          color: AppColors.raspberry,
          visualDensity: VisualDensity.compact,
        );
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Material(
        color: Colors.white.withValues(alpha: count > 0 ? 1 : 0.7),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: count > 0 ? AppColors.raspberry : AppColors.blush,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: onInfo,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          good.name,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          '${good.priceText}・${good.heldText}',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.inkSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              button(
                Icons.remove_circle_outline_rounded,
                '減らす',
                count > 0 ? () => onCount(count - good.unit) : null,
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 24),
                child: Text(
                  '$count',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: count > 0 ? AppColors.raspberry : AppColors.inkSoft,
                  ),
                ),
              ),
              button(
                Icons.add_circle_outline_rounded,
                '増やす',
                more ? () => onCount(count + good.unit) : null,
              ),
              TextButton(
                onPressed: more ? () => onCount(good.max) : null,
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                child: const Text('全部'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
