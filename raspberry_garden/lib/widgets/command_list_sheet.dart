import 'package:flutter/material.dart';

import '../models/command_catalog.dart';
import '../theme/app_theme.dart';
import 'garden_popup.dart';
import 'battle/battle_controls.dart';
import 'garden_ornament.dart';

/// チャットの入力欄の横に置く「コマンド」のボタン。押すと一覧を開く。
class CommandListButton extends StatelessWidget {
  const CommandListButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: glassCard(radius: 18, opacity: .98),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: const SizedBox(
              height: 54,
              width: 69,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.auto_stories_rounded, size: 20, color: AppColors.raspberry),
                  SizedBox(height: 1),
                  Flexible(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'コマンド',
                          style: TextStyle(
                            color: AppColors.ink,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// コマンドの一覧の窓。分類ごとにたたんで並べ、上の欄で探せる。
/// 押すと、そのまま送る・値を選んで送る・入力欄に頭を入れる・入力欄に書き足す・複数をつないで送る。
class CommandListSheet extends StatefulWidget {
  const CommandListSheet({
    super.key,
    required this.categories,
    required this.onSend,
    required this.onFill,
    this.onInsert,
  });

  final List<CommandCategory> categories;

  /// 送るコマンドを決めたとき。
  final ValueChanged<String> onSend;

  /// 入力欄に入れる頭（例：「?enc 」）。
  final ValueChanged<String> onFill;

  /// 入力欄の今の位置に書き足す文字（例：「[生命B]」）。無ければ onFill と同じ。
  final ValueChanged<String>? onInsert;

  @override
  State<CommandListSheet> createState() => _CommandListSheetState();
}

class _CommandListSheetState extends State<CommandListSheet> {
  final _searchCtrl = TextEditingController();

  /// 開いている分類（見出し）。開けるのは1つだけ（ほかはたたむ）。
  String? _openCategory;

  /// 見出しの位置（開いた見出しを上まで送るため）。
  final Map<String, GlobalKey> _headerKeys = {};

  /// 値を選ぶ項目のうち、今開いているもの（コマンドの頭）。
  String? _open;

  String get _query => _searchCtrl.text.trim().toLowerCase();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _tap(CommandEntry entry) {
    switch (entry.action) {
      case CommandAction.choose:
        setState(() => _open = _open == entry.command ? null : entry.command);
      case CommandAction.fill:
        widget.onFill('${entry.command} ');
      case CommandAction.insert:
        (widget.onInsert ?? widget.onFill)(entry.command);
      case CommandAction.chain:
        _openChain();
      case CommandAction.send:
        widget.onSend(entry.command);
    }
  }

  /// ?chain：1行に1つずつコマンドを書いて、改行でつないで送る。
  Future<void> _openChain() async {
    final text = await showDialog<String>(
      context: context,
      builder: (_) => const _ChainDialog(),
    );
    if (text != null && text.isNotEmpty) widget.onSend('?chain\n$text');
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height * 0.75;
    final query = _query;
    // 探しているときは、当てはまる項目だけを、分類を開いて並べる
    final shown = [
      for (final category in widget.categories)
        (
          category: category,
          entries: query.isEmpty
              ? category.entries
              : category.entries
                    .where((e) => e.searchText.toLowerCase().contains(query))
                    .toList(),
        ),
    ].where((c) => c.entries.isNotEmpty).toList();
    return GardenPopup(
      height: height,
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        children: [
          Row(
            children: [
              const GardenSprig(width: 42),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'コマンド一覧',
                  style: TextStyle(
                    fontSize: 17,
                    color: AppColors.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: '閉じる',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded, color: AppColors.inkSoft, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() => _open = null),
            decoration: InputDecoration(
              hintText: 'コマンドや説明で探す（例：HP、?set）',
              isDense: true,
              filled: true,
              fillColor: AppColors.cream,
              hintStyle: const TextStyle(color: AppColors.inkSoft, fontSize: 13),
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: AppColors.inkSoft,
                size: 20,
              ),
              suffixIcon: query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: '探すのをやめる',
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () => setState(() {
                        _searchCtrl.clear();
                        _open = null;
                      }),
                    ),
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: const BorderSide(color: AppColors.blush, width: 1.5),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: const BorderSide(
                  color: AppColors.raspberry,
                  width: 1.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: shown.isEmpty
                ? const Center(
                    child: Text(
                      '当てはまるコマンドがありません',
                      style: TextStyle(color: AppColors.inkSoft),
                    ),
                  )
                : ListView(
                    children: [
                      for (final c in shown) ...[
                        _categoryHeader(c.category, c.entries.length, query),
                        if (query.isNotEmpty ||
                            _openCategory == c.category.title)
                          for (final entry in c.entries) _entry(entry),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  /// 分類を開く（ほかはたたむ）・たたむ。開いたら、その見出しを一覧の上まで送る。
  void _toggleCategory(String title, GlobalKey key) {
    final opening = _openCategory != title;
    setState(() {
      _openCategory = opening ? title : null;
      _open = null;
    });
    if (!opening) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = key.currentContext;
      if (context == null || !context.mounted) return;
      Scrollable.ensureVisible(
        context,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  static IconData _categoryIcon(String title) => switch (title) {
    '便利機能' => Icons.auto_awesome_rounded,
    'データベース' => Icons.auto_stories_rounded,
    'キャラクター' => Icons.person_rounded,
    '所有品' => Icons.inventory_2_rounded,
    '装備' => Icons.checkroom_rounded,
    '別のキャラクター' => Icons.people_alt_rounded,
    '探索・戦闘' => Icons.explore_rounded,
    'バトル（ダイス・NPC）' => Icons.shield_rounded,
    'ダイスの書き方（入力欄に書き足す）' => Icons.casino_rounded,
    _ => Icons.folder_rounded,
  };

  /// 分類の見出し。押すと開く・たたむ（探しているときは開いたまま）。
  Widget _categoryHeader(CommandCategory category, int count, String query) {
    final open = query.isNotEmpty || _openCategory == category.title;
    final key = _headerKeys.putIfAbsent(category.title, GlobalKey.new);
    return Padding(
      key: key,
      padding: const EdgeInsets.only(top: 6),
      child: Material(
        color: open ? AppColors.blush : Colors.white.withValues(alpha: .86),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: query.isNotEmpty
              ? null
              : () => _toggleCategory(category.title, key),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 11, 6, 11),
            child: Row(
              children: [
                Icon(_categoryIcon(category.title), size: 18, color: AppColors.raspberry),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    category.title,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                Container(
                  constraints: const BoxConstraints(minWidth: 27),
                  decoration: BoxDecoration(
                    color: open ? Colors.white : AppColors.petal,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  child: Text(
                    '$count',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.raspberry, fontSize: 12),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  color: AppColors.raspberry,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _entry(CommandEntry entry) {
    final open = _open == entry.command;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _tap(entry),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.label,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (entry.usage.isNotEmpty)
                        Text(
                          entry.usage,
                          style: const TextStyle(
                            color: AppColors.raspberry,
                            fontSize: 12,
                          ),
                        ),
                      Text(
                        entry.description,
                        style: const TextStyle(
                          color: AppColors.inkSoft,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  _hintIcon(entry, open),
                  color: AppColors.raspberry,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final choice in entry.choices)
                  BattlePillButton(
                    label: choice,
                    style: 'secondary',
                    onTap: () => widget.onSend('${entry.command} $choice'),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  /// 押したときに何が起きるかの目印。
  static IconData _hintIcon(CommandEntry entry, bool open) =>
      switch (entry.action) {
        CommandAction.choose =>
          open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
        CommandAction.fill => Icons.edit_rounded,
        CommandAction.insert => Icons.add_circle_outline_rounded,
        CommandAction.chain => Icons.playlist_add_rounded,
        CommandAction.send => Icons.send_rounded,
      };
}

/// ?chain の窓。1行に1つずつコマンドを書く。空の行は送らない。
class _ChainDialog extends StatefulWidget {
  const _ChainDialog();

  @override
  State<_ChainDialog> createState() => _ChainDialogState();
}

class _ChainDialogState extends State<_ChainDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  String get _lines => _ctrl.text
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .join('\n');

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('コマンドをつなげる'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '1行に1つずつコマンドを書くと、上から順にまとめて送ります（?chain）。',
              style: TextStyle(color: AppColors.inkSoft, fontSize: 12.5),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _ctrl,
              autofocus: true,
              minLines: 4,
              maxLines: 8,
              keyboardType: TextInputType.multiline,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: '?hp -10\n?sp -5',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('やめる'),
        ),
        TextButton(
          onPressed: _lines.isEmpty
              ? null
              : () => Navigator.of(context).pop(_lines),
          child: const Text('送る'),
        ),
      ],
    );
  }
}
