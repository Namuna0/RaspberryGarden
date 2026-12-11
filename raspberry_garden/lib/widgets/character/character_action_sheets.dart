import 'package:flutter/material.dart';

import '../../models/character_slots.dart';
import '../../pages/character_text_page.dart';
import '../../session/app_session.dart';
import '../../theme/app_theme.dart';
import '../battle/battle_controls.dart';

const equipmentPath = '/api/character/equipment';
const inventoryPath = '/api/character/inventory';

/// ステータスの画面の下の操作：称号の追加。
List<Widget> statusFooter(BuildContext context, CharacterActions actions) => [
  BattlePillButton(
    label: '称号を追加',
    style: 'primary',
    onTap: actions.busy ? null : () => _openSheet(context, _TitleAddSheet(actions: actions)),
  ),
];

/// 所有品の画面の下の操作：アイテムの更新（今のページのリストの数を増減する）。
List<Widget> inventoryFooter(BuildContext context, CharacterActions actions) => [
  BattlePillButton(
    label: 'アイテムを更新',
    style: 'primary',
    onTap: actions.busy ? null : () => _openSheet(context, _ItemUpdateSheet(actions: actions)),
  ),
];

/// 装備の画面の下の操作：着脱（欄ごとに、所有品の装備に付け替える・外す）。
List<Widget> equipmentFooter(BuildContext context, AppSession session, CharacterActions actions) => [
  BattlePillButton(
    label: '着脱',
    style: 'primary',
    onTap: actions.busy || !actions.texts.containsKey(equipmentPath)
        ? null
        : () => _openSheet(context, _EquipmentSheet(session: session, actions: actions)),
  ),
];

void _openSheet(BuildContext context, Widget sheet) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => sheet,
  );
}

/// 操作の窓の外枠（白いガラスの窓、見出し、中身）。キーボードが出ても隠れないよう、下に余白を取る。
class _SheetShell extends StatelessWidget {
  const _SheetShell({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
        decoration: glassCard(radius: 24, opacity: 0.97),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  style: const TextStyle(color: AppColors.ink, fontSize: 15, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

const _hint = TextStyle(color: AppColors.inkSoft, fontSize: 12.5, height: 1.5);

InputDecoration _field(String hint) => InputDecoration(
      hintText: hint,
      isDense: true,
      filled: true,
      fillColor: AppColors.cream,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.blush, width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.blush, width: 1.5),
      ),
    );

/// 習得称号の追加（?add sta 習得称号 名前）。
class _TitleAddSheet extends StatefulWidget {
  const _TitleAddSheet({required this.actions});

  final CharacterActions actions;

  @override
  State<_TitleAddSheet> createState() => _TitleAddSheetState();
}

class _TitleAddSheetState extends State<_TitleAddSheet> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    Navigator.of(context).pop();
    widget.actions.send('?add sta 習得称号 $name');
  }

  @override
  Widget build(BuildContext context) {
    final ok = isPlainName(_name.text.trim()) && !widget.actions.busy;
    return _SheetShell(
      title: '称号を追加',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('習得称号に追加します。名前は空白を含めず、一つの言葉で書いてください。', style: _hint),
          const SizedBox(height: 10),
          TextField(
            controller: _name,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.send,
            onSubmitted: (_) {
              if (ok) _submit();
            },
            decoration: _field('称号の名前'),
          ),
          const SizedBox(height: 12),
          BattlePillButton(label: '追加する', style: 'primary', onTap: ok ? _submit : null),
        ],
      ),
    );
  }
}

/// 所有品のアイテムの更新（?stgp ページ リスト名 アイテム名 増減個数）。
class _ItemUpdateSheet extends StatefulWidget {
  const _ItemUpdateSheet({required this.actions});

  final CharacterActions actions;

  @override
  State<_ItemUpdateSheet> createState() => _ItemUpdateSheetState();
}

class _ItemUpdateSheetState extends State<_ItemUpdateSheet> {
  String? _list;
  final _item = TextEditingController();
  final _count = TextEditingController();

  @override
  void dispose() {
    _item.dispose();
    _count.dispose();
    super.dispose();
  }

  int? get _amount => int.tryParse(_count.text.trim());

  bool get _ok =>
      _list != null && isPlainName(_item.text.trim()) && (_amount ?? 0) != 0 && !widget.actions.busy;

  void _submit() {
    final list = _list!;
    final item = _item.text.trim();
    final amount = _amount!;
    Navigator.of(context).pop();
    widget.actions.send(storageCommand(widget.actions.page, list, item, amount));
  }

  @override
  Widget build(BuildContext context) {
    final busy = widget.actions.busy;
    return _SheetShell(
      title: '所有品を更新（ページ ${widget.actions.page}）',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('リストを選び、アイテム名と増減個数を入れます。減らすときは「-」を付けます（例：-2）。', style: _hint),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final list in storageListNames)
                SizedBox(
                  width: 100,
                  child: BattlePillButton(
                    label: list,
                    style: _list == list ? 'primary' : 'secondary',
                    onTap: busy ? null : () => setState(() => _list = list),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _item,
            onChanged: (_) => setState(() {}),
            decoration: _field('アイテム名'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _count,
            onChanged: (_) => setState(() {}),
            keyboardType: const TextInputType.numberWithOptions(signed: true),
            decoration: _field('増減個数（例：3、-2）'),
          ),
          const SizedBox(height: 12),
          BattlePillButton(label: '更新する', style: 'primary', onTap: _ok ? _submit : null),
        ],
      ),
    );
  }
}

/// 装備の着脱。欄ごとに「変える」（所有品の装備から選ぶ）と「外す」。
/// 欄の並びは「?set eqp」と同じで、変えた欄だけ書き換えて、ほかの欄はそのまま送る。
class _EquipmentSheet extends StatefulWidget {
  const _EquipmentSheet({required this.session, required this.actions});

  final AppSession session;
  final CharacterActions actions;

  @override
  State<_EquipmentSheet> createState() => _EquipmentSheetState();
}

class _EquipmentSheetState extends State<_EquipmentSheet> {
  /// 所有品の装備（今のページ）。読めないあいだは null。
  List<String>? _items;
  String? _error;

  /// 品を選んでいる欄（番号）。
  int? _choosing;

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  Future<void> _loadItems() async {
    try {
      final text = await widget.session.character.text(
        path: inventoryPath,
        me: widget.session.userId,
      );
      if (!mounted) return;
      setState(() => _items = readEquipmentItems(text.text).where(isPlainName).toList());
    } catch (e) {
      debugPrint('equipment items error: $e');
      if (mounted) setState(() => _error = '所有品を読めませんでした');
    }
  }

  void _send(List<String> slots, int index, String value) {
    Navigator.of(context).pop();
    widget.actions.send(equipmentCommand(slots, index, value));
  }

  Widget _slotRow(int index, List<String> slots) {
    final value = slots[index];
    final busy = widget.actions.busy;
    final items = _items;
    final canChange = !busy && items != null && items.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 84,
            child: Text(
              equipmentSlotLabels[index],
              style: const TextStyle(color: AppColors.raspberry, fontSize: 13, fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? 'なし' : value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: value.isEmpty ? AppColors.inkSoft : AppColors.ink,
                fontSize: 13.5,
              ),
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 72,
            child: BattlePillButton(
              label: '変える',
              style: _choosing == index ? 'primary' : 'secondary',
              onTap: canChange
                  ? () => setState(() => _choosing = _choosing == index ? null : index)
                  : null,
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 64,
            child: BattlePillButton(
              label: '外す',
              style: 'danger',
              onTap: !busy && value.isNotEmpty ? () => _send(slots, index, '') : null,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _chooser(List<String> slots) {
    final index = _choosing!;
    return [
      const SizedBox(height: 12),
      Text(
        '${equipmentSlotLabels[index]}に付ける品',
        style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final item in _items ?? const <String>[])
            BattlePillButton(
              label: item,
              style: 'secondary',
              onTap: () => _send(slots, index, item),
            ),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final slotsText = widget.actions.texts[equipmentPath];
    final slots = slotsText == null ? const <String>[] : readEquipmentSlots(slotsText.text);
    final items = _items;
    return _SheetShell(
      title: '装備を着脱（ページ ${widget.actions.page}）',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '「変える」で所有品の装備から選び、「外す」で空にします。（所有品の数は変わりません）',
            style: _hint,
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: AppColors.danger, fontSize: 12.5)),
          ],
          if (items != null && items.isEmpty) ...[
            const SizedBox(height: 8),
            const Text('所有品に装備がありません。', style: _hint),
          ],
          const SizedBox(height: 8),
          if (slots.isEmpty)
            const Text('装備を読めませんでした。', style: _hint)
          else
            for (var i = 0; i < slots.length; i++) _slotRow(i, slots),
          if (_choosing != null && slots.isNotEmpty) ..._chooser(slots),
        ],
      ),
    );
  }
}
