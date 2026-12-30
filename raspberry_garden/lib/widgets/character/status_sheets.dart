import 'package:flutter/material.dart';

import '../../models/character_slots.dart';
import '../../pages/character_text_page.dart';
import '../battle/battle_controls.dart';
import 'sheet_parts.dart';

/// 入れる欄の種類（コマンドに送れる形か確かめる）。
enum StatusFieldKind {
  /// 空白の無い名前。
  name,

  /// 整数（-32768〜32767）。
  integer,

  /// 小数も書ける数（倍率）。
  number,
}

/// 入れる欄一つ（見出し・今の値・種類）。[optional] なら空けてもよい。
class StatusField {
  const StatusField(this.label, this.value, this.kind, {this.optional = false});

  final String label;
  final String value;
  final StatusFieldKind kind;
  final bool optional;

  bool accepts(String text) {
    final t = text.trim();
    if (t.isEmpty) return optional;
    return switch (kind) {
      StatusFieldKind.name => isPlainName(t),
      StatusFieldKind.integer => (int.tryParse(t) ?? 99999).abs() <= 32767,
      StatusFieldKind.number => double.tryParse(t)?.isFinite ?? false,
    };
  }
}

/// いくつかの欄をまとめて書き換え、一つのコマンドで送る窓（基本・能力値・属性値・リソース倍率）。
class StatusFieldsSheet extends StatefulWidget {
  const StatusFieldsSheet({
    super.key,
    required this.actions,
    required this.title,
    required this.hint,
    required this.fields,
    required this.command,
  });

  final CharacterActions actions;
  final String title;
  final String hint;
  final List<StatusField> fields;

  /// 入れた値（欄の順）から、送るコマンドの文章を作る。
  final String Function(List<String> values) command;

  @override
  State<StatusFieldsSheet> createState() => _StatusFieldsSheetState();
}

class _StatusFieldsSheetState extends State<StatusFieldsSheet> {
  late final _controllers = [
    for (final f in widget.fields) TextEditingController(text: f.value),
  ];

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> get _values => [for (final c in _controllers) c.text.trim()];

  bool _valid(int i) => widget.fields[i].accepts(_controllers[i].text);

  bool get _changed {
    for (var i = 0; i < widget.fields.length; i++) {
      if (_controllers[i].text.trim() != widget.fields[i].value) return true;
    }
    return false;
  }

  bool get _ok =>
      !widget.actions.busy &&
      _changed &&
      [
        for (var i = 0; i < widget.fields.length; i++) _valid(i),
      ].every((v) => v);

  void _submit() {
    final command = widget.command(_values);
    Navigator.of(context).pop();
    widget.actions.send(command);
  }

  @override
  Widget build(BuildContext context) {
    return SheetShell(
      title: widget.title,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.hint, style: sheetHint),
          const SizedBox(height: 10),
          for (var i = 0; i < widget.fields.length; i++) ...[
            Row(
              children: [
                SizedBox(
                  width: 96,
                  child: Text(widget.fields[i].label, style: sheetHint),
                ),
                Expanded(
                  child: TextField(
                    controller: _controllers[i],
                    onChanged: (_) => setState(() {}),
                    keyboardType: widget.fields[i].kind == StatusFieldKind.name
                        ? TextInputType.text
                        : const TextInputType.numberWithOptions(
                            signed: true,
                            decimal: true,
                          ),
                    decoration: sheetField(widget.fields[i].label).copyWith(
                      errorText: _valid(i) ? null : _error(widget.fields[i]),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 4),
          BattlePillButton(
            label: 'この値にする',
            style: 'primary',
            onTap: _ok ? _submit : null,
          ),
        ],
      ),
    );
  }

  static String _error(StatusField f) => switch (f.kind) {
    StatusFieldKind.name => '空白の無い名前を入れてください',
    StatusFieldKind.integer => '整数を入れてください',
    StatusFieldKind.number => '数を入れてください',
  };
}

/// 一つの数を新しい値にする窓（レベル・経験値・決意・今のHPなど）。増減のコマンドで差を送る。
class StatusTargetSheet extends StatefulWidget {
  const StatusTargetSheet({
    super.key,
    required this.actions,
    required this.title,
    required this.current,
    required this.command,
    this.hint,
  });

  final CharacterActions actions;
  final String title;
  final int current;

  /// 新しい値から、送るコマンドの文章を作る。
  final String Function(int target) command;
  final String? hint;

  @override
  State<StatusTargetSheet> createState() => _StatusTargetSheetState();
}

class _StatusTargetSheetState extends State<StatusTargetSheet> {
  late final _target = TextEditingController(text: '${widget.current}');

  @override
  void dispose() {
    _target.dispose();
    super.dispose();
  }

  int? get _value {
    final n = int.tryParse(_target.text.trim());
    return n == null || (n - widget.current).abs() > 32767 ? null : n;
  }

  void _step(int delta) =>
      setState(() => _target.text = '${(_value ?? widget.current) + delta}');

  void _submit(int target) {
    final command = widget.command(target);
    Navigator.of(context).pop();
    widget.actions.send(command);
  }

  @override
  Widget build(BuildContext context) {
    final value = _value;
    final ok = value != null && value != widget.current && !widget.actions.busy;
    return SheetShell(
      title: widget.title,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.hint ?? '今は ${widget.current} です。新しい値にします。',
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
                  onTap: () => _step(-1),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _target,
                  textAlign: TextAlign.center,
                  keyboardType: const TextInputType.numberWithOptions(
                    signed: true,
                  ),
                  onChanged: (_) => setState(() {}),
                  decoration: sheetField('値'),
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
            label: value == null ? '整数を入れてください' : '$value にする',
            style: 'primary',
            onTap: ok ? () => _submit(value) : null,
          ),
        ],
      ),
    );
  }
}

/// 一覧に名前を足す窓（習得スキル・習得称号など）。
class StatusAddSheet extends StatefulWidget {
  const StatusAddSheet({
    super.key,
    required this.actions,
    required this.list,
    required this.current,
    required this.command,
    this.hint,
  });

  final CharacterActions actions;
  final String list;

  /// 今の一覧（同じ名前は足せない）。
  final List<String> current;
  final String Function(String name) command;
  final String? hint;

  @override
  State<StatusAddSheet> createState() => _StatusAddSheetState();
}

class _StatusAddSheetState extends State<StatusAddSheet> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _ok {
    final name = _name.text.trim();
    return isPlainName(name) &&
        !widget.current.contains(name) &&
        !widget.actions.busy;
  }

  void _submit() {
    final command = widget.command(_name.text.trim());
    Navigator.of(context).pop();
    widget.actions.send(command);
  }

  @override
  Widget build(BuildContext context) {
    return SheetShell(
      title: '${widget.list}に足す',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.hint ?? '足す名前（空白なし）を入れます。外すときは、一覧の名前を押します。',
            style: sheetHint,
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _name,
            onChanged: (_) => setState(() {}),
            decoration: sheetField('名前'),
          ),
          const SizedBox(height: 12),
          BattlePillButton(
            label: '足す',
            style: 'primary',
            onTap: _ok ? _submit : null,
          ),
        ],
      ),
    );
  }
}

/// 一覧の名前一つを外す窓。
class StatusRemoveSheet extends StatelessWidget {
  const StatusRemoveSheet({
    super.key,
    required this.actions,
    required this.list,
    required this.name,
    required this.command,
  });

  final CharacterActions actions;
  final String list;
  final String name;
  final String command;

  @override
  Widget build(BuildContext context) {
    return SheetShell(
      title: '$list：$name',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('「$name」を$listから外します。', style: sheetHint),
          const SizedBox(height: 12),
          BattlePillButton(
            label: '外す',
            style: 'danger',
            onTap: actions.busy || !isPlainName(name)
                ? null
                : () {
                    Navigator.of(context).pop();
                    actions.send(command);
                  },
          ),
        ],
      ),
    );
  }
}

/// コマンドを1つ送るだけの窓（説明と、送るボタン）。特殊ステートの行動不能の切り替えなど。
class StatusCommandSheet extends StatelessWidget {
  const StatusCommandSheet({
    super.key,
    required this.actions,
    required this.title,
    required this.hint,
    required this.label,
    required this.command,
    this.style = 'primary',
  });

  final CharacterActions actions;
  final String title;
  final String hint;
  final String label;
  final String command;
  final String style;

  @override
  Widget build(BuildContext context) {
    return SheetShell(
      title: title,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(hint, style: sheetHint),
          const SizedBox(height: 12),
          BattlePillButton(
            label: label,
            style: style,
            onTap: actions.busy
                ? null
                : () {
                    Navigator.of(context).pop();
                    actions.send(command);
                  },
          ),
        ],
      ),
    );
  }
}
