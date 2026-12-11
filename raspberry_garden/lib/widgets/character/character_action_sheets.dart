import 'package:flutter/material.dart';

import '../../models/character_slots.dart';
import '../../pages/character_text_page.dart';
import '../../session/app_session.dart';
import '../../theme/app_theme.dart';
import '../battle/battle_controls.dart';
import 'sheet_parts.dart';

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
    // 着脱は、今使っているページにだけ働く。ほかのページを見ているあいだは、先に「このページに切り替え」を押す。
    onTap: actions.busy || !actions.onCurrentPage || !actions.texts.containsKey(equipmentPath)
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
    return SheetShell(
      title: '称号を追加',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('習得称号に追加します。名前は空白を含めず、一つの言葉で書いてください。', style: sheetHint),
          const SizedBox(height: 10),
          TextField(
            controller: _name,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.send,
            onSubmitted: (_) {
              if (ok) _submit();
            },
            decoration: sheetField('称号の名前'),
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
    return SheetShell(
      title: '所有品を更新（ページ ${widget.actions.page}）',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('リストを選び、アイテム名と増減個数を入れます。減らすときは「-」を付けます（例：-2）。', style: sheetHint),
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
            decoration: sheetField('アイテム名'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _count,
            onChanged: (_) => setState(() {}),
            keyboardType: const TextInputType.numberWithOptions(signed: true),
            decoration: sheetField('増減個数（例：3、-2）'),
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
      setState(() => _items = readEquipmentItems(text.text).where((item) => isPlainName(item) && item != multiSlotFiller).toList());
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
          // 両手武器などのもう片方の欄は「複部位装備」で埋める
          BattlePillButton(
            label: multiSlotFiller,
            style: 'secondary',
            onTap: () => _send(slots, index, multiSlotFiller),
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
    return SheetShell(
      title: '装備を着脱（ページ ${widget.actions.page}）',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '「変える」で所有品の装備から選び、「外す」で空にします。（所有品の数は変わりません）\n'
            '両手武器などは、もう片方の欄を「複部位装備」にします。',
            style: sheetHint,
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: AppColors.danger, fontSize: 12.5)),
          ],
          if (items != null && items.isEmpty) ...[
            const SizedBox(height: 8),
            const Text('所有品に装備がありません。', style: sheetHint),
          ],
          const SizedBox(height: 8),
          if (slots.isEmpty)
            const Text('装備を読めませんでした。', style: sheetHint)
          else
            for (var i = 0; i < slots.length; i++) _slotRow(i, slots),
          if (_choosing != null && slots.isNotEmpty) ..._chooser(slots),
        ],
      ),
    );
  }
}
