import 'package:flutter/material.dart';

import '../../api/adventure_api.dart';
import '../../theme/app_theme.dart';
import '../garden_popup.dart';

/// 冒険の画面の宣言で開く窓。入力（対象・料理・使用方法・判定方法・目標値）を手元で集め、
/// 宣言の確認と処理結果を出す。やめるときは窓を閉じるだけで、サーバーには何も送らない。

/// 選択肢から選んでもらう。やめたら null。[dismissible] が false なら、やめられない（振った判定から選ぶとき）。
Future<AdventureAnswer?> showAdventureNeed(
  BuildContext context,
  AdventureNeed need, {
  String heading = '',
  bool dismissible = true,
}) {
  if (need.kind == 'number') return _showNumber(context, need, heading);
  return showModalBottomSheet<AdventureAnswer>(
    context: context,
    isScrollControlled: true,
    isDismissible: dismissible,
    enableDrag: dismissible,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => PopScope(
      canPop: dismissible,
      child: _NeedSheet(
        need: need,
        heading: heading,
        dismissible: dismissible,
        onAnswer: (answer) => Navigator.of(sheetContext).pop(answer),
      ),
    ),
  );
}

/// 目標値を入れてもらう。やめたら null。
Future<AdventureAnswer?> _showNumber(
  BuildContext context,
  AdventureNeed need,
  String heading,
) => showDialog<AdventureAnswer>(
  context: context,
  builder: (dialogContext) => _NumberDialog(need: need, heading: heading),
);

/// 宣言の確認。宣言するなら true。やめたら false（サーバーには何も送らない）。
Future<bool> showDeclarationConfirm(
  BuildContext context, {
  required String label,
  required String preview,
  List<String> picks = const [],
}) async {
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => _ConfirmSheet(
      label: label,
      preview: preview,
      picks: picks,
      onAnswer: (value) => Navigator.of(sheetContext).pop(value),
    ),
  );
  return ok == true;
}

/// 処理結果。[againLabel] があれば「もう一度」のボタンを出し、押されたら true。
Future<bool> showDeclarationResult(
  BuildContext context, {
  required String label,
  required List<String> log,
  String? againLabel,
}) async {
  final again = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => _ResultSheet(
      label: label,
      log: log,
      againLabel: againLabel,
      onClose: (value) => Navigator.of(sheetContext).pop(value),
    ),
  );
  return again == true;
}

class _SheetFrame extends StatelessWidget {
  const _SheetFrame({
    required this.icon,
    required this.title,
    required this.children,
    this.footer,
  });

  final IconData icon;
  final String title;
  final List<Widget> children;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: GardenPopup(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.75,
      ),
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: AppColors.raspberry),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Flexible(child: ListView(shrinkWrap: true, children: children)),
          if (footer != null) ...[const SizedBox(height: 10), footer!],
        ],
      ),
    ),
  );
}

class _NeedSheet extends StatefulWidget {
  const _NeedSheet({
    required this.need,
    required this.heading,
    required this.dismissible,
    required this.onAnswer,
  });

  final AdventureNeed need;
  final String heading;
  final bool dismissible;
  final ValueChanged<AdventureAnswer> onAnswer;

  @override
  State<_NeedSheet> createState() => _NeedSheetState();
}

class _NeedSheetState extends State<_NeedSheet> {
  final _picked = <String>[];
  final _text = TextEditingController();

  bool get _multi => widget.need.max > 1;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _tap(String value) {
    if (!_multi) {
      widget.onAnswer(AdventureAnswer([value]));
      return;
    }
    setState(() {
      // 重ねて選べるときは、押すたびに1回ずつ足す（やり直すで消す）
      if (widget.need.repeat) {
        if (_picked.length < widget.need.max) _picked.add(value);
      } else if (_picked.contains(value)) {
        _picked.remove(value);
      } else if (_picked.length < widget.need.max) {
        _picked.add(value);
      }
    });
  }

  /// 選んだ回数（重ねて選べるとき）。
  int _count(String value) => _picked.where((v) => v == value).length;

  @override
  Widget build(BuildContext context) {
    final need = widget.need;
    final text = _text.text.trim();
    return _SheetFrame(
      icon: Icons.touch_app_rounded,
      title: widget.heading.isEmpty ? need.title : widget.heading,
      children: [
        if (need.detail.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              need.detail,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.5,
                color: AppColors.ink,
              ),
            ),
          ),
        if (widget.heading.isNotEmpty || need.detail.isNotEmpty)
          Text(
            need.title,
            style: TextStyle(fontSize: 13, color: AppColors.inkSoft),
          ),
        if (_multi)
          Text(
            need.repeat
                ? '同じものを重ねて、合わせて${need.max}回まで選べます（押すたびに1回）'
                : need.min > 1
                ? '${need.min}〜${need.max}つ選んでください'
                : '${need.max}つまで選べます',
            style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
          ),
        if (need.choices.isEmpty && !need.freeText)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '選べるものがありません。',
              style: TextStyle(fontSize: 13, color: AppColors.inkSoft),
            ),
          ),
        for (final c in need.choices)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: _ChoiceButton(
              label: need.repeat && _count(c.value) > 0
                  ? '${c.label}　×${_count(c.value)}'
                  : c.label,
              selected: _picked.contains(c.value),
              multi: _multi,
              onTap: () => _tap(c.value),
            ),
          ),
        if (need.freeText) ...[
          const SizedBox(height: 10),
          TextField(
            controller: _text,
            decoration: const InputDecoration(
              labelText: '調べる物・場所の名前',
              isDense: true,
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ],
      footer: Row(
        children: [
          if (widget.dismissible)
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('やめる'),
            ),
          if (need.repeat && _picked.isNotEmpty)
            TextButton(
              onPressed: () => setState(_picked.clear),
              child: const Text('やり直す'),
            ),
          const Spacer(),
          if (need.freeText && text.isNotEmpty)
            FilledButton(
              onPressed: () =>
                  widget.onAnswer(AdventureAnswer(const [], text: text)),
              child: const Text('名前で決める'),
            )
          else if (_multi)
            FilledButton(
              onPressed: _picked.isEmpty || _picked.length < need.min
                  ? null
                  : () => widget.onAnswer(AdventureAnswer([..._picked])),
              child: const Text('決める'),
            ),
        ],
      ),
    );
  }
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({
    required this.label,
    required this.selected,
    required this.multi,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool multi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? AppColors.blush : Colors.white,
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.raspberry : AppColors.blush,
          ),
        ),
        child: Row(
          children: [
            if (multi) ...[
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 18,
                color: AppColors.raspberry,
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.ink,
                ),
              ),
            ),
            if (!multi)
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppColors.raspberry,
              ),
          ],
        ),
      ),
    ),
  );
}

class _NumberDialog extends StatefulWidget {
  const _NumberDialog({required this.need, required this.heading});

  final AdventureNeed need;
  final String heading;

  @override
  State<_NumberDialog> createState() => _NumberDialogState();
}

class _NumberDialogState extends State<_NumberDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  num? get _value => num.tryParse(_ctrl.text.trim());

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.heading.isEmpty ? widget.need.inputLabel : widget.heading,
    ),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.need.detail.isNotEmpty) ...[
          Flexible(
            child: SingleChildScrollView(
              child: Text(
                widget.need.detail,
                style: const TextStyle(fontSize: 12, height: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        Text(widget.need.title, style: const TextStyle(fontSize: 13)),
        const SizedBox(height: 8),
        TextField(
          controller: _ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: widget.need.inputLabel,
            isDense: true,
          ),
          onChanged: (_) => setState(() {}),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('やめる'),
      ),
      TextButton(
        onPressed: _value == null
            ? null
            : () => Navigator.of(
                context,
              ).pop(AdventureAnswer([_ctrl.text.trim()])),
        child: const Text('決める'),
      ),
    ],
  );
}

class _ConfirmSheet extends StatelessWidget {
  const _ConfirmSheet({
    required this.label,
    required this.preview,
    required this.picks,
    required this.onAnswer,
  });

  final String label;
  final String preview;
  final List<String> picks;
  final ValueChanged<bool> onAnswer;

  @override
  Widget build(BuildContext context) => _SheetFrame(
    icon: Icons.auto_awesome_rounded,
    title: label,
    children: [
      if (preview.isNotEmpty)
        SelectableText(
          preview,
          style: TextStyle(fontSize: 13, height: 1.6, color: AppColors.ink),
        ),
      for (final p in picks)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            p,
            style: TextStyle(fontSize: 12.5, color: AppColors.inkSoft),
          ),
        ),
    ],
    footer: Row(
      children: [
        TextButton(onPressed: () => onAnswer(false), child: const Text('取消')),
        const Spacer(),
        FilledButton.icon(
          onPressed: () => onAnswer(true),
          icon: const Icon(Icons.check_rounded, size: 18),
          label: const Text('宣言'),
        ),
      ],
    ),
  );
}

class _ResultSheet extends StatelessWidget {
  const _ResultSheet({
    required this.label,
    required this.log,
    required this.againLabel,
    required this.onClose,
  });

  final String label;
  final List<String> log;
  final String? againLabel;
  final ValueChanged<bool> onClose;

  @override
  Widget build(BuildContext context) => _SheetFrame(
    icon: Icons.receipt_long_rounded,
    title: '処理結果：$label',
    children: [
      if (log.isEmpty)
        Text('宣言しました。', style: TextStyle(fontSize: 13, color: AppColors.ink)),
      SelectableText(
        log.join('\n'),
        style: TextStyle(fontSize: 13, height: 1.6, color: AppColors.ink),
      ),
    ],
    footer: Row(
      children: [
        TextButton(onPressed: () => onClose(false), child: const Text('閉じる')),
        const Spacer(),
        if (againLabel != null)
          FilledButton.icon(
            onPressed: () => onClose(true),
            icon: const Icon(Icons.replay_rounded, size: 18),
            label: Text(againLabel!),
          ),
      ],
    ),
  );
}

/// 選んだ答えの短い文章（宣言の確認の窓に並べる）。
String adventureAnswerText(AdventureNeed need, AdventureAnswer answer) {
  final head = switch (need.kind) {
    'number' => '目標値',
    'targets' => '対象',
    'dish' => '〈${need.category}〉',
    'option' => '使用方法',
    'rollMode' => '判定方法',
    _ => need.title,
  };
  final labels = answer.text != null
      ? [answer.text!]
      : [
          for (final v in answer.values)
            need.choices
                    .where((c) => c.value == v)
                    .map((c) => c.label)
                    .firstOrNull ??
                v,
        ];
  return '$head：${labels.join('、')}';
}
