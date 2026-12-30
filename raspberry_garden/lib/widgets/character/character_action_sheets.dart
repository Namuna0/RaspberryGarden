import 'package:flutter/material.dart';

import '../../api/api_client.dart';
import '../../models/character_growth.dart';
import '../../models/character_slots.dart';
import '../../models/character_status_edit.dart';
import '../../pages/character_text_page.dart';
import '../../services/beta_test_switch.dart';
import '../../session/app_session.dart';
import '../../theme/app_theme.dart';
import '../battle/battle_controls.dart';
import '../creation/creation_parts.dart' show showCreationDetail;
import 'character_text_view.dart';
import 'growth_sheet.dart';
import 'sheet_parts.dart';
import 'status_sheets.dart';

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

/// ステータスの画面：押した欄だけを、既存のコマンドで変える。
/// - 基本（種族・性別・ライフパス・バースプレイス）：?set sta
/// - 能力値：内訳（基礎・成長・ライフパス・クラス・称号・種族倍率）は自動で求める値なので変えない。
///   押すと成長点の割り振りを開き、成長だけを増やす（振り戻し不可。サーバーが ?set vit などで行う）
/// - 属性値：内訳（基礎・称号・種族倍率）は自動で求める値なので押せない
/// - リソース（最大値・今の値）と特殊ステートは、宣言の処理が自動で記録するので、ここでは変えない（押せない）
/// - 成長（レベル・経験値・決意）：?level・?exp・?det（新しい値との差を送る）
/// - 習得称号・習得クラス・習得特性・習得スキル：見出しで足し、名前で外す（?add sta・?remove sta）
/// - 設定クラス：習得クラスから付け外し
/// - ディスティニースパイク：見出しで足し、名前で個数を変える（?sta ディスティニースパイク）
class StatusEditor extends CharacterEditor {
  const StatusEditor(this.session);

  final AppSession session;

  static const _appliedClass = '設定クラス';

  @override
  bool canTap(CharacterTap tap) {
    final label = tap.label;
    // βテストスイッチが OFF なら、基本・成長・習得の一覧・ディスティニースパイクは手で変えない
    final beta = BetaTestSwitch.enabled.value;
    if (label == null) {
      // 能力値は見出しのボタンだけ（各能力値の行は同じ割り振りの窓なので押せない）
      if (tap.heading == _appliedClass || tap.heading == statusAbilityHeading) {
        return true;
      }
      if (!beta) return false;
      if (statusLists.contains(tap.heading)) return true;
      return tap.heading == statusSpike &&
          (tap.isHeading || readSpikeEntry(tap.value) != null);
    }
    if (!beta) return false;
    return switch (tap.heading) {
      '基本' => statusBasicLabels.contains(label),
      '成長' => statusGrowthCommands.containsKey(label),
      // リソース・特殊ステートは、宣言の処理が既存のコマンドで記録する値なので、手では変えない
      _ => false,
    };
  }

  @override
  void open(BuildContext context, CharacterActions actions, CharacterTap tap) {
    final text = actions.texts[statusPath]?.text ?? '';
    final label = tap.label;
    // 能力値は、成長点の割り振りだけ（ほかの内訳は自動で求める値）
    if (tap.heading == statusAbilityHeading) {
      _openSheet(
        context,
        GrowthSheet(session: session, actions: actions, focus: label),
      );
      return;
    }
    final sheet = label == null
        ? _listSheet(actions, tap, text)
        : _valueSheet(actions, tap, label, text);
    if (sheet == null) {
      _notice(context, 'この欄は、今の表示から読み取れませんでした。');
      return;
    }
    _openSheet(context, sheet);
  }

  /// 設定クラスの付け外しを、サーバーに1つずつ頼む。サーバーは ?add sta 設定クラス・?remove sta 設定クラス に加えて、
  /// 能力値のクラスの値と、変わった分の能力値B・最大値も既存のコマンドで合わせる。結果は1つずつ窓で見せる。
  Future<void> _runAppliedClass(
    BuildContext context,
    CharacterActions actions,
    List<(String, bool)> changes,
  ) async {
    for (final (name, add) in changes) {
      CharacterRunResult result;
      try {
        result = await session.character.appliedClass(
          appUserId: session.userId,
          name: name,
          add: add,
        );
      } on ApiException catch (e) {
        result = CharacterRunResult(ok: false, message: e.message);
      } catch (e) {
        debugPrint('applied class error: $e');
        result = const CharacterRunResult(ok: false, message: '送信できませんでした。');
      }
      if (!context.mounted) return;
      await showRunResult(
        context,
        title: add ? '設定クラスに「$name」を付ける' : '設定クラスから「$name」を外す',
        ok: result.ok,
        message: result.message,
        record: result.record,
      );
      if (!result.ok) break;
    }
    await actions.reload?.call();
  }

  /// 一覧（見出し・名前）を押したとき。
  Widget? _listSheet(CharacterActions actions, CharacterTap tap, String text) {
    final heading = tap.heading;
    if (heading == _appliedClass) {
      return _ChoiceListSheet(
        actions: actions,
        listName: _appliedClass,
        focus: tap.isHeading ? null : tap.value,
        current: readListUnder(text, _appliedClass),
        options: Future.value(readListUnder(text, '習得クラス')),
        optionsName: '習得クラス',
        command: appliedClassCommand,
        run: (context, changes) => _runAppliedClass(context, actions, changes),
      );
    }
    if (heading == statusSpike) {
      if (tap.isHeading) {
        return StatusAddSheet(
          actions: actions,
          list: statusSpike,
          current: [
            for (final e in readListUnder(text, statusSpike))
              if (readSpikeEntry(e) case final s?) s.name,
          ],
          hint: '名前（ライフパス・特性・スキルなど、空白なし）を入れて 1 個足します。個数を変えるときは、一覧の名前を押します。',
          command: (name) => spikeCommand(name, 1),
        );
      }
      final entry = readSpikeEntry(tap.value);
      if (entry == null) return null;
      return StatusTargetSheet(
        actions: actions,
        title: '$statusSpike：${entry.name}',
        current: entry.count,
        hint: '今は ${entry.count} 個です。新しい個数にします（0 にすると外れます）。',
        command: (target) => spikeCommand(entry.name, target - entry.count),
      );
    }
    final current = readListUnder(text, heading);
    if (tap.isHeading) {
      return StatusAddSheet(
        actions: actions,
        list: heading,
        current: current,
        command: (name) => statusListCommand(heading, name, add: true),
      );
    }
    return StatusRemoveSheet(
      actions: actions,
      list: heading,
      name: tap.value,
      command: statusListCommand(heading, tap.value, add: false),
    );
  }

  /// 【ラベル】を押したとき。
  Widget? _valueSheet(
    CharacterActions actions,
    CharacterTap tap,
    String label,
    String text,
  ) {
    if (tap.heading == '基本') {
      final parts = readBasicParts(text);
      return StatusFieldsSheet(
        actions: actions,
        title: '基本',
        hint:
            '種族・性別・ライフパス・バースプレイスを、まとめて設定します（?set sta）。名前は空白なしで入れます。'
            'ライフパスは2つまでで、空けてもかまいません。',
        fields: [
          for (final (i, (name, optional)) in const [
            ('種族', false),
            ('性別', false),
            ('ライフパス1', true),
            ('ライフパス2', true),
            ('バースプレイス', false),
          ].indexed)
            StatusField(
              name,
              parts[i],
              StatusFieldKind.name,
              optional: optional,
            ),
        ],
        command: basicCommand,
      );
    }
    if (statusGrowthCommands[label] case final command?) {
      final current = readLeadingInt(tap.value);
      if (current == null) return null;
      return StatusTargetSheet(
        actions: actions,
        title: label,
        current: current,
        command: (target) => deltaCommand(command, current, target),
      );
    }
    return null;
  }
}

/// 装備の画面：装備の欄を押すとその欄だけを付け替え、「装備スキル」を押すと習得スキルから付け外しする。
/// 「所持品」は、見出しで新しいアイテムを入れ、アイテムを押すとその数を変える（?inv）。
/// どちらもキャラクターが今使っているページに働くので、ほかのページを見ているあいだは案内だけ出す。
class EquipmentEditor extends CharacterEditor {
  const EquipmentEditor(this.session);

  final AppSession session;

  static const _skills = '装備スキル';
  static const _carried = '所持品';

  @override
  bool canTap(CharacterTap tap) =>
      (tap.heading == '装備' && equipmentSlotLabels.contains(tap.label)) ||
      (tap.heading == _skills && tap.label == null) ||
      (tap.heading == _carried &&
          tap.label == null &&
          (tap.isHeading || readCountEntry(tap.value) != null));

  @override
  void open(BuildContext context, CharacterActions actions, CharacterTap tap) {
    if (!actions.onCurrentPage) {
      _notice(context, 'このページの装備を変えるには、先に「このページに切り替え」を押してください。');
      return;
    }
    final text = actions.texts[equipmentPath]?.text ?? '';
    if (tap.heading == _carried) {
      // 所持品（?inv アイテム名 増減個数。今の装備ページに働く）
      final entry = readCountEntry(tap.value);
      _openSheet(
        context,
        entry == null
            ? _ItemAddSheet(
                actions: actions,
                list: _carried,
                title: '$_carriedに入れる',
                command: carriedItemCommand,
              )
            : _ItemCountSheet(
                actions: actions,
                list: _carried,
                item: entry.name,
                count: entry.count,
                title: '$_carried：${entry.name}',
                command: carriedItemCommand,
              ),
      );
      return;
    }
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
          detail: session.database.text,
          limit: actions.texts[equipmentPath]?.skillLimit,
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

  /// βテストスイッチが OFF なら、新しく足すこと・増やすことはできない（減らす・削除だけ）。
  @override
  bool canTap(CharacterTap tap) =>
      storageListNames.contains(tap.heading) &&
      tap.label == null &&
      (tap.isHeading
          ? BetaTestSwitch.enabled.value
          : readCountEntry(tap.value) != null);

  @override
  void open(BuildContext context, CharacterActions actions, CharacterTap tap) {
    final entry = readCountEntry(tap.value);
    final beta = BetaTestSwitch.enabled.value;
    if (entry == null && !beta) return;
    _openSheet(
      context,
      entry == null
          ? _ItemAddSheet(actions: actions, list: tap.heading)
          : _ItemCountSheet(
              actions: actions,
              list: tap.heading,
              item: entry.name,
              count: entry.count,
              decreaseOnly: !beta,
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
    this.detail,
    this.run,
    this.limit,
  });

  final CharacterActions actions;
  final String listName;

  /// 付けられる数の上限（装備スキル）。null なら出さない。
  final int? limit;

  /// 付け外しをサーバーの専用の処理で行うとき（設定クラス）。(名前, 付けるか) の順に渡す。null なら [command] を送る。
  final Future<void> Function(
    BuildContext context,
    List<(String, bool)> changes,
  )?
  run;
  final String? focus;
  final List<String> current;
  final Future<List<String>> options;
  final String optionsName;
  final String Function(String name, {required bool add}) command;

  /// 名前の詳細の文章を読む。null のときは詳細を出さない。
  final Future<String?> Function(String name)? detail;

  /// 上限まで付けているか（上限が分からなければ false）。
  bool get _full => limit != null && _count() >= limit!;

  /// 上限を超えて付けようとしたときの知らせ（付けない）。
  void _refuseOverLimit(BuildContext context) => showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('$listNameは${limit}個までです'),
      content: Text('今は${_count()}個付けています。新しく付けるには、先にほかの$listNameを外してください。'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('閉じる'),
        ),
      ],
    ),
  );

  /// 今付いている数（名前として読めるものだけ）。
  int _count() =>
      current.where((name) => isPlainName(name) && name != 'なし').length;

  void _info(BuildContext context, String name) =>
      showCreationDetail(context, name, detail!);

  void _send(BuildContext context, List<(String, bool)> changes) {
    final navigator = Navigator.of(context);
    final outer = navigator.context;
    navigator.pop();
    final custom = run;
    if (custom != null) {
      custom(outer, changes);
      return;
    }
    actions.sendEach([
      for (final (name, add) in changes) command(name, add: add),
    ]);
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
            onLongPress: detail == null ? null : () => _info(context, name),
            onTap: actions.busy
                ? null
                : () {
                    // 上限まで付けているときは、新しく付けない（替えるのは数が変わらないので付けられる）
                    if (focused == null && !current.contains(name) && _full) {
                      _refuseOverLimit(context);
                      return;
                    }
                    _send(
                      context,
                      focused == null
                          ? [(name, !current.contains(name))]
                          : [(focused, false), (name, true)],
                    );
                  },
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final focused = focus;
    return SheetShell(
      title: focused == null ? listName : '$listName：$focused',
      onInfo: detail != null && focused != null && isPlainName(focused)
          ? () => _info(context, focused)
          : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            focused == null
                ? '$optionsNameから選びます。色の付いたものが今の$listNameです。押すと付け外しします。'
                      '${detail == null ? '' : '\n長押しで詳細を見られます。'}'
                : '「$focused」を外すか、ほかの$optionsNameに替えます。'
                      '${detail == null ? '' : '\n長押しで詳細を見られます。'}',
            style: sheetHint,
          ),
          if (limit case final max?) ...[
            const SizedBox(height: 6),
            Text(
              '$listName ${_count()}/$max'
              '${_count() > max
                  ? '（装備できる数を超えています）'
                  : _count() == max
                  ? '（上限です）'
                  : ''}',
              style: TextStyle(
                color: _count() > max ? AppColors.danger : AppColors.raspberry,
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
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
                  : () => _send(context, [(focused, false)]),
            ),
          ],
        ],
      ),
    );
  }
}

/// 装備の欄を一つだけ付け替える。所有品の装備（ページをめくれる）か、ほかの欄に付けている装備から選ぶ。
/// 出すのは、アイテムデータの装備部位がこの欄に合う装備だけ。一覧に無いものは名前を入れて付けられる（サーバーが装備部位を確かめる）。
/// 付け替えはサーバーが行い、両手の装備は左手、複数の部位を使う防具は胴体に付けて、ほかの欄を「複部位装備」にする。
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

  /// 所有品の装備（読んだページ）のうち、この欄に付けられるもの。読んでいるあいだは null。
  List<String>? _items;

  /// 装備部位がこの欄に合わないので一覧から外した装備。
  List<String> _unfit = const [];

  /// ほかの欄に付けている装備のうち、この欄に付けられるもの。
  List<String> _wornFits = const [];

  bool _sending = false;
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
      final names = readEquipmentItems(
        text.text,
      ).where((item) => isPlainName(item) && item != multiSlotFiller).toList();
      final slots = await _equipSlots({...names, ..._worn}.toList());
      if (!mounted || page != _page) return;
      final label = equipmentSlotLabels[widget.index];
      setState(() {
        _shownPage = text.page;
        _wornFits = [
          for (final n in _worn)
            if (fitsEquipmentSlot(label, slots[n])) n,
        ];
        _items = [
          for (final n in names)
            if (fitsEquipmentSlot(label, slots[n])) n,
        ];
        _unfit = [
          for (final n in names)
            if (!fitsEquipmentSlot(label, slots[n])) n,
        ];
      });
    } catch (e) {
      debugPrint('equipment items error: $e');
      if (mounted && page == _page) setState(() => _error = '所有品を読めませんでした');
    }
  }

  /// アイテムデータの装備部位。読めなかったときは空（どれも付けられないとして、一覧に出さない）。
  Future<Map<String, List<String>>> _equipSlots(List<String> names) async {
    try {
      return await widget.session.database.equipSlots(names);
    } catch (e) {
      debugPrint('equip slots error: $e');
      return const {};
    }
  }

  void _info(String name) =>
      showCreationDetail(context, name, widget.session.database.text);

  void _turn(int page) {
    _page = page;
    _loadItems();
  }

  /// サーバーに付け替えを頼み（value が空なら外す）、結果を窓で知らせてから読み直す。
  Future<void> _send(String value) async {
    if (_sending) return;
    setState(() => _sending = true);
    final label = equipmentSlotLabels[widget.index];
    CharacterRunResult result;
    try {
      result = await widget.session.character.equip(
        appUserId: widget.session.userId,
        slot: label,
        item: value,
      );
    } on ApiException catch (e) {
      result = CharacterRunResult(ok: false, message: e.message);
    } catch (e) {
      debugPrint('equip error: $e');
      result = const CharacterRunResult(ok: false, message: '送信できませんでした。');
    }
    if (!mounted) return;
    final navigator = Navigator.of(context);
    final resultContext = navigator.context;
    navigator.pop();
    await showRunResult(
      resultContext,
      title: value.isEmpty ? '【$label】を外す' : '【$label】に《$value》を付ける',
      ok: result.ok,
      message: result.message,
      record: result.record,
    );
    await widget.actions.reload?.call();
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
          onLongPress: item == multiSlotFiller ? null : () => _info(item),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final index = widget.index;
    final value = index < widget.slots.length ? widget.slots[index] : '';
    final busy = widget.actions.busy || _sending;
    final items = _items;
    final worn = _wornFits
        .where((name) => !(items ?? const <String>[]).contains(name))
        .toList();
    final typed = _name.text.trim();
    return SheetShell(
      title: '${equipmentSlotLabels[index]}：${value.isEmpty ? 'なし' : value}',
      onInfo: isPlainName(value) && value != multiSlotFiller
          ? () => _info(value)
          : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '装備を選んで付け替えます。（所有品の数は変わりません）\n'
            'アイテムデータの装備部位に書かれた欄にだけ付けられます。'
            '両手の装備は左手に、複数の部位を使う防具は胴体に付き、ほかの欄は「$multiSlotFiller」になります。'
            'その欄にあった装備は外れます。\n'
            '長押しで詳細を見られます。',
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
            Text(
              _unfit.isEmpty
                  ? 'このページの所有品に装備はありません。ページを変えるか、下で名前を入れてください。'
                  : 'このページの所有品に、この欄に付けられる装備はありません。ページを変えるか、下で名前を入れてください。',
              style: sheetHint,
            )
          else
            _pills(items, value, busy),
          if (items != null && _unfit.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '装備部位が「${equipmentSlotLabels[index]}」に合わないので出していません：${_unfit.join('、')}',
              style: sheetHint,
            ),
          ],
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
    this.title,
    this.command,
    this.decreaseOnly = false,
  });

  final CharacterActions actions;
  final String list;
  final String item;
  final int count;

  /// 減らす・削除だけ（βテストスイッチが OFF のとき）。今の個数より多くはできない。
  final bool decreaseOnly;

  /// 窓の見出し（無いときは「リスト：アイテム（ページ N）」）。
  final String? title;

  /// 増減を送るコマンド（無いときは ?stgp 見ているページ リスト名）。
  final String Function(String item, int amount)? command;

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
    if (n == null || n < 0) return null;
    if (widget.decreaseOnly && n > widget.count) return null;
    return n;
  }

  void _step(int delta) {
    final max = widget.decreaseOnly ? widget.count : 99999;
    final next = ((_value ?? widget.count) + delta).clamp(0, max);
    setState(() => _target.text = '$next');
  }

  void _submit(int target) {
    Navigator.of(context).pop();
    final amount = target - widget.count;
    widget.actions.send(
      widget.command?.call(widget.item, amount) ??
          storageCommand(widget.actions.page, widget.list, widget.item, amount),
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
      title:
          widget.title ??
          '${widget.list}：${widget.item}（ページ ${widget.actions.page}）',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.decreaseOnly
                ? '今は ${widget.count} 個です。減らすか、削除できます（0 にすると一覧から消えます）。増やすことはできません。'
                : '今は ${widget.count} 個です。新しい個数にします（0 にすると一覧から消えます）。',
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
                  onTap:
                      widget.decreaseOnly &&
                          (value ?? widget.count) >= widget.count
                      ? null
                      : () => _step(1),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          BattlePillButton(
            label: value == null
                ? (widget.decreaseOnly
                      ? '0〜${widget.count} の個数を入れてください'
                      : '個数を入れてください')
                : '$value 個にする',
            style: 'primary',
            onTap: ok ? () => _submit(value) : null,
          ),
          if (widget.decreaseOnly) ...[
            const SizedBox(height: 8),
            BattlePillButton(
              label: '削除する',
              style: 'danger',
              onTap: widget.actions.busy || !isPlainName(widget.item)
                  ? null
                  : () => _submit(0),
            ),
          ],
          // 所有品のアイテムは、別のリスト（装備・貴重品・レシピ…）へ移せる
          if (widget.command == null &&
              storageListNames.contains(widget.list)) ...[
            const SizedBox(height: 8),
            BattlePillButton(
              label: '別のリストへ移す',
              style: 'secondary',
              onTap: widget.actions.busy || !isPlainName(widget.item)
                  ? null
                  : () {
                      Navigator.of(context).pop();
                      _openSheet(
                        context,
                        _ItemMoveSheet(
                          actions: widget.actions,
                          list: widget.list,
                          item: widget.item,
                          count: widget.count,
                        ),
                      );
                    },
            ),
          ],
        ],
      ),
    );
  }
}

/// 所有品のアイテムを、同じページの別のリストへ移す。
/// 移す先に入れて（?stgp ページ リスト名 アイテム名 個数）、もとのリストから同じ数を減らす。
/// 合わせた数は変わらないので、βテストスイッチが OFF でも使える。
class _ItemMoveSheet extends StatefulWidget {
  const _ItemMoveSheet({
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
  State<_ItemMoveSheet> createState() => _ItemMoveSheetState();
}

class _ItemMoveSheetState extends State<_ItemMoveSheet> {
  late final _count = TextEditingController(text: '${widget.count}');
  String? _target;

  @override
  void dispose() {
    _count.dispose();
    super.dispose();
  }

  int? get _amount {
    final n = int.tryParse(_count.text.trim());
    return n == null || n < 1 || n > widget.count ? null : n;
  }

  void _submit(String target, int amount) {
    Navigator.of(context).pop();
    widget.actions.sendEach(
      moveStorageCommands(
        widget.actions.page,
        widget.list,
        target,
        widget.item,
        amount,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final amount = _amount;
    final target = _target;
    return SheetShell(
      title: '${widget.item}を別のリストへ移す（ページ ${widget.actions.page}）',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '今は「${widget.list}」に ${widget.count} 個あります。移す先のリストと、移す数を選んでください。',
            style: sheetHint,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final name in storageListNames)
                if (name != widget.list)
                  SizedBox(
                    width: 104,
                    child: BattlePillButton(
                      label: name,
                      style: name == target ? 'primary' : 'secondary',
                      onTap: () => setState(() => _target = name),
                    ),
                  ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _count,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
            decoration: sheetField('移す数（1〜${widget.count}）'),
          ),
          const SizedBox(height: 12),
          BattlePillButton(
            label: target == null
                ? '移す先のリストを選んでください'
                : amount == null
                ? '1〜${widget.count} の数を入れてください'
                : '「$target」へ $amount 個移す',
            style: 'primary',
            onTap: target == null || amount == null || widget.actions.busy
                ? null
                : () => _submit(target, amount),
          ),
        ],
      ),
    );
  }
}

/// 所有品の一覧に、新しいアイテムを入れる（?stgp ページ リスト名 アイテム名 個数）。
class _ItemAddSheet extends StatefulWidget {
  const _ItemAddSheet({
    required this.actions,
    required this.list,
    this.title,
    this.command,
  });

  final CharacterActions actions;
  final String list;

  /// 窓の見出し（無いときは「リストに入れる（ページ N）」）。
  final String? title;

  /// 入れるコマンド（無いときは ?stgp 見ているページ リスト名）。
  final String Function(String item, int amount)? command;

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
      widget.command?.call(item, amount) ??
          storageCommand(widget.actions.page, widget.list, item, amount),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SheetShell(
      title: widget.title ?? '${widget.list}に入れる（ページ ${widget.actions.page}）',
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
