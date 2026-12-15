import 'package:flutter/material.dart';

import '../../models/character_slots.dart';
import '../../pages/character_text_page.dart';
import '../../session/app_session.dart';
import '../../theme/app_theme.dart';
import '../battle/battle_controls.dart';
import 'character_text_view.dart';
import 'sheet_parts.dart';

export 'character_text_view.dart' show CharacterTap;

const statusPath = '/api/character/status';
const equipmentPath = '/api/character/equipment';
const inventoryPath = '/api/character/inventory';

void _openSheet(BuildContext context, Widget sheet) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => sheet,
  );
}

void _notice(BuildContext context, String text) {
  ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(SnackBar(content: Text(text)));
}

/// ステータスの画面：「設定クラス」（見出し・クラス）を押すと、習得クラスから付け外しする。
class StatusEditor extends CharacterEditor {
  const StatusEditor();

  static const _heading = '設定クラス';

  @override
  bool canTap(CharacterTap tap) => tap.heading == _heading && tap.label == null;

  @override
  void open(BuildContext context, CharacterActions actions, CharacterTap tap) {
    final text = actions.texts[statusPath]?.text ?? '';
    _openSheet(
      context,
      _ChoiceListSheet(
        actions: actions,
        listName: _heading,
        focus: tap.isHeading ? null : tap.value,
        current: readListUnder(text, _heading),
        options: Future.value(readListUnder(text, '習得クラス')),
        optionsName: '習得クラス',
        command: appliedClassCommand,
      ),
    );
  }
}

/// 装備の画面：装備の欄を押すとその欄だけを付け替え、「装備スキル」を押すと習得スキルから付け外しする。
/// どちらもキャラクターが今使っているページに働くので、ほかのページを見ているあいだは案内だけ出す。
class EquipmentEditor extends CharacterEditor {
  const EquipmentEditor(this.session);

  final AppSession session;

  static const _skills = '装備スキル';

  @override
  bool canTap(CharacterTap tap) =>
      (tap.heading == '装備' && equipmentSlotLabels.contains(tap.label)) ||
      (tap.heading == _skills && tap.label == null);

  @override
  void open(BuildContext context, CharacterActions actions, CharacterTap tap) {
    if (!actions.onCurrentPage) {
      _notice(context, 'このページの装備を変えるには、先に「このページに切り替え」を押してください。');
      return;
    }
    final text = actions.texts[equipmentPath]?.text ?? '';
    if (tap.heading == _skills) {
      _openSheet(
        context,
        _ChoiceListSheet(
          actions: actions,
          listName: _skills,
          focus: tap.isHeading ? null : tap.value,
          current: readListUnder(text, _skills),
          options: session.character
              .text(path: statusPath, me: session.userId)
              .then((status) => readListUnder(status.text, '習得スキル')),
          optionsName: '習得スキル',
          command: equippedSkillCommand,
        ),
      );
      return;
    }
    _openSheet(
      context,
      _SlotSheet(
        session: session,
        actions: actions,
        slots: readEquipmentSlots(text),
        index: equipmentSlotLabels.indexOf(tap.label!),
      ),
    );
  }
}

/// 所有品の画面：アイテムを押すとその数を増減し、一覧の見出し（●素材 など）を押すと新しいアイテムを入れる。
/// 見ているページ（めくったページでも）のリストに働く。
class InventoryEditor extends CharacterEditor {
  const InventoryEditor();

  @override
  bool canTap(CharacterTap tap) =>
      storageListNames.contains(tap.heading) &&
      tap.label == null &&
      (tap.isHeading || readCountEntry(tap.value) != null);

  @override
  void open(BuildContext context, CharacterActions actions, CharacterTap tap) {
    final entry = readCountEntry(tap.value);
    _openSheet(
      context,
      entry == null
          ? _ItemAddSheet(actions: actions, list: tap.heading)
          : _ItemCountSheet(
              actions: actions,
              list: tap.heading,
              item: entry.name,
              count: entry.count,
            ),
    );
  }
}

/// 一覧の付け外し（設定クラス・装備スキル）。
/// 見出しを押したとき：候補ごとに、付いていれば外し、付いていなければ付ける。
/// 要素を押したとき（[focus]）：その要素を外すか、付いていない候補に替える。
class _ChoiceListSheet extends StatelessWidget {
  const _ChoiceListSheet({
    required this.actions,
    required this.listName,
    required this.focus,
    required this.current,
    required this.options,
    required this.optionsName,
    required this.command,
  });

  final CharacterActions actions;
  final String listName;
  final String? focus;
  final List<String> current;
  final Future<List<String>> options;
  final String optionsName;
  final String Function(String name, {required bool add}) command;

  void _send(BuildContext context, List<String> commands) {
    Navigator.of(context).pop();
    actions.sendEach(commands);
  }

  Widget _pills(BuildContext context, List<String> options) {
    final focused = focus;
    final names = focused == null
        ? <String>{...options, ...current}.where(isPlainName).toList()
        : options
              .where((name) => isPlainName(name) && !current.contains(name))
              .toList();
    if (names.isEmpty) {
      return Text(
        focused == null ? '$optionsNameがありません。' : '替えられる$optionsNameがありません。',
        style: sheetHint,
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final name in names)
          BattlePillButton(
            label: name,
            style: focused == null && current.contains(name)
                ? 'primary'
                : 'secondary',
            onTap: actions.busy
                ? null
                : () => _send(
                    context,
                    focused == null
                        ? [command(name, add: !current.contains(name))]
                        : [
                            command(focused, add: false),
                            command(name, add: true),
                          ],
                  ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final focused = focus;
    return SheetShell(
      title: focused == null ? listName : '$listName：$focused',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            focused == null
                ? '$optionsNameから選びます。色の付いたものが今の$listNameです。押すと付け外しします。'
                : '「$focused」を外すか、ほかの$optionsNameに替えます。',
            style: sheetHint,
          ),
          const SizedBox(height: 10),
          FutureBuilder<List<String>>(
            future: options,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text(
                  '$optionsNameを読めませんでした。',
                  style: TextStyle(color: AppColors.danger, fontSize: 12.5),
                );
              }
              final list = snapshot.data;
              if (list == null) {
                return Center(
                  child: CircularProgressIndicator(color: AppColors.raspberry),
                );
              }
              return _pills(context, list);
            },
          ),
          if (focused != null) ...[
            const SizedBox(height: 14),
            BattlePillButton(
              label: '外す',
              style: 'danger',
              onTap: actions.busy || !isPlainName(focused)
                  ? null
                  : () => _send(context, [command(focused, add: false)]),
            ),
          ],
        ],
      ),
    );
  }
}

/// 装備の欄を一つだけ付け替える。所有品の装備（ページをめくれる）か、ほかの欄に付けている装備から選ぶ。
/// 一覧に無いものは、名前を入れて付けられる。外すこともできる。
class _SlotSheet extends StatefulWidget {
  const _SlotSheet({
    required this.session,
    required this.actions,
    required this.slots,
    required this.index,
  });

  final AppSession session;
  final CharacterActions actions;
  final List<String> slots;
  final int index;

  @override
  State<_SlotSheet> createState() => _SlotSheetState();
}

class _SlotSheetState extends State<_SlotSheet> {
  static const _maxPage = 999;

  /// 読んでいる所有品のページ。null のときは、キャラクターが今使っている所有品のページ。
  int? _page;

  /// Bot が答えた、読んだ所有品のページ。
  int? _shownPage;

  /// 所有品の装備（読んだページ）。読んでいるあいだは null。
  List<String>? _items;
  String? _error;
  final _name = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _loadItems() async {
    final page = _page;
    setState(() {
      _items = null;
      _error = null;
    });
    try {
      final text = await widget.session.character.text(
        path: inventoryPath,
        me: widget.session.userId,
        page: page,
      );
      if (!mounted || page != _page) return;
      setState(() {
        _shownPage = text.page;
        _items = readEquipmentItems(text.text)
            .where((item) => isPlainName(item) && item != multiSlotFiller)
            .toList();
      });
    } catch (e) {
      debugPrint('equipment items error: $e');
      if (mounted && page == _page) setState(() => _error = '所有品を読めませんでした');
    }
  }

  void _turn(int page) {
    _page = page;
    _loadItems();
  }

  void _send(String value) {
    Navigator.of(context).pop();
    widget.actions.send(equipmentCommand(widget.slots, widget.index, value));
  }

  /// ほかの欄に付けている装備（左手から右手へ移すときなど）。
  List<String> get _worn => [
    for (var i = 0; i < widget.slots.length; i++)
      if (i != widget.index &&
          isPlainName(widget.slots[i]) &&
          widget.slots[i] != multiSlotFiller)
        widget.slots[i],
  ];

  Widget _pageRow() {
    final shown = _shownPage ?? _page;
    return Row(
      children: [
        Text(
          '所有品の装備',
          style: TextStyle(
            color: AppColors.ink,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
        const Spacer(),
        IconButton(
          tooltip: '所有品の前のページ',
          visualDensity: VisualDensity.compact,
          onPressed: shown != null && shown > 1 ? () => _turn(shown - 1) : null,
          icon: Icon(Icons.chevron_left_rounded, color: AppColors.raspberry),
        ),
        Text(
          shown == null ? 'ページ …' : 'ページ $shown',
          style: TextStyle(color: AppColors.ink, fontSize: 13),
        ),
        IconButton(
          tooltip: '所有品の次のページ',
          visualDensity: VisualDensity.compact,
          onPressed: shown != null && shown < _maxPage
              ? () => _turn(shown + 1)
              : null,
          icon: Icon(Icons.chevron_right_rounded, color: AppColors.raspberry),
        ),
      ],
    );
  }

  Widget _pills(List<String> names, String value, bool busy) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final item in names)
        BattlePillButton(
          label: item,
          style: item == value ? 'primary' : 'secondary',
          onTap: busy || item == value ? null : () => _send(item),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final index = widget.index;
    final value = index < widget.slots.length ? widget.slots[index] : '';
    final busy = widget.actions.busy;
    final items = _items;
    final worn = _worn
        .where((name) => !(items ?? const <String>[]).contains(name))
        .toList();
    final typed = _name.text.trim();
    return SheetShell(
      title: '${equipmentSlotLabels[index]}：${value.isEmpty ? 'なし' : value}',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '装備を選んで付け替えます。（所有品の数は変わりません）\n'
            '両手武器などは、もう片方の欄を「$multiSlotFiller」にします。',
            style: sheetHint,
          ),
          const SizedBox(height: 6),
          _pageRow(),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: AppColors.danger, fontSize: 12.5),
            )
          else if (items == null)
            Center(child: CircularProgressIndicator(color: AppColors.raspberry))
          else if (items.isEmpty)
            Text('このページの所有品に装備はありません。ページを変えるか、下で名前を入れてください。', style: sheetHint)
          else
            _pills(items, value, busy),
          if (worn.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'ほかの欄に付けている装備',
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            _pills(worn, value, busy),
          ],
          const SizedBox(height: 12),
          _pills([multiSlotFiller], value, busy),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _name,
                  onChanged: (_) => setState(() {}),
                  decoration: sheetField('名前を入れて付ける'),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 84,
                child: BattlePillButton(
                  label: '付ける',
                  style: 'primary',
                  onTap: busy || !isPlainName(typed) || typed == value
                      ? null
                      : () => _send(typed),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          BattlePillButton(
            label: '外す',
            style: 'danger',
            onTap: busy || value.isEmpty ? null : () => _send(''),
          ),
        ],
      ),
    );
  }
}

/// 所有品のアイテム一つの数を変える（?stgp ページ リスト名 アイテム名 増減個数）。
class _ItemCountSheet extends StatefulWidget {
  const _ItemCountSheet({
    required this.actions,
    required this.list,
    required this.item,
    required this.count,
  });

  final CharacterActions actions;
  final String list;
  final String item;
  final int count;

  @override
  State<_ItemCountSheet> createState() => _ItemCountSheetState();
}

class _ItemCountSheetState extends State<_ItemCountSheet> {
  late final _target = TextEditingController(text: '${widget.count}');

  @override
  void dispose() {
    _target.dispose();
    super.dispose();
  }

  int? get _value {
    final n = int.tryParse(_target.text.trim());
    return n == null || n < 0 ? null : n;
  }

  void _step(int delta) {
    final next = ((_value ?? widget.count) + delta).clamp(0, 99999);
    setState(() => _target.text = '$next');
  }

  void _submit(int target) {
    Navigator.of(context).pop();
    widget.actions.send(
      storageCommand(
        widget.actions.page,
        widget.list,
        widget.item,
        target - widget.count,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final value = _value;
    final ok =
        value != null &&
        value != widget.count &&
        !widget.actions.busy &&
        isPlainName(widget.item);
    return SheetShell(
      title: '${widget.list}：${widget.item}（ページ ${widget.actions.page}）',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '今は ${widget.count} 個です。新しい個数にします（0 にすると一覧から消えます）。',
            style: sheetHint,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              SizedBox(
                width: 56,
                child: BattlePillButton(
                  label: '－',
                  style: 'secondary',
                  onTap: (value ?? 0) > 0 ? () => _step(-1) : null,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _target,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: sheetField('個数'),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 56,
                child: BattlePillButton(
                  label: '＋',
                  style: 'secondary',
                  onTap: () => _step(1),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          BattlePillButton(
            label: value == null ? '個数を入れてください' : '$value 個にする',
            style: 'primary',
            onTap: ok ? () => _submit(value) : null,
          ),
        ],
      ),
    );
  }
}

/// 所有品の一覧に、新しいアイテムを入れる（?stgp ページ リスト名 アイテム名 個数）。
class _ItemAddSheet extends StatefulWidget {
  const _ItemAddSheet({required this.actions, required this.list});

  final CharacterActions actions;
  final String list;

  @override
  State<_ItemAddSheet> createState() => _ItemAddSheetState();
}

class _ItemAddSheetState extends State<_ItemAddSheet> {
  final _item = TextEditingController();
  final _count = TextEditingController(text: '1');

  @override
  void dispose() {
    _item.dispose();
    _count.dispose();
    super.dispose();
  }

  int? get _amount => int.tryParse(_count.text.trim());

  bool get _ok =>
      isPlainName(_item.text.trim()) &&
      (_amount ?? 0) > 0 &&
      !widget.actions.busy;

  void _submit() {
    final item = _item.text.trim();
    final amount = _amount!;
    Navigator.of(context).pop();
    widget.actions.send(
      storageCommand(widget.actions.page, widget.list, item, amount),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SheetShell(
      title: '${widget.list}に入れる（ページ ${widget.actions.page}）',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('アイテム名（空白なし）と個数を入れます。すでにあるアイテムなら、その数に足します。', style: sheetHint),
          const SizedBox(height: 10),
          TextField(
            controller: _item,
            onChanged: (_) => setState(() {}),
            decoration: sheetField('アイテム名'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _count,
            onChanged: (_) => setState(() {}),
            keyboardType: TextInputType.number,
            decoration: sheetField('個数'),
          ),
          const SizedBox(height: 12),
          BattlePillButton(
            label: '入れる',
            style: 'primary',
            onTap: _ok ? _submit : null,
          ),
        ],
      ),
    );
  }
}
