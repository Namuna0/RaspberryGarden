import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

/// 文章の中で押された要素。直前の●見出しと、【ラベル】と値、または一覧の要素。
class CharacterTap {
  const CharacterTap({required this.heading, this.label, this.value = ''});

  /// 直前の●見出し（無ければ空）。
  final String heading;

  /// 【ラベル】の名前。一覧の要素や見出しそのものは null。
  final String? label;

  /// 【ラベル】の値、または一覧の要素（「鉄剣×1 10/10」など）。見出しそのものは空。
  final String value;

  /// 見出しそのもの（●設定クラス など）が押されたか。
  bool get isHeading => label == null && value.isEmpty;

  @override
  String toString() => 'CharacterTap($heading, $label, $value)';
}

/// キャラクターの文章を見やすく表示する。
/// ●見出し、【項目】（ラベル＋値）、《名前》×数（名前と数を左右に分ける）、《名前》説明（続けて書く）、✥ページ、―― のフレーバー。
/// [canTap] が認めた要素は、押せる札として出し、押すと [onTap] に渡す（その要素だけを変える窓を開く）。
class CharacterTextView extends StatelessWidget {
  const CharacterTextView({
    super.key,
    required this.text,
    this.canTap,
    this.onTap,
    this.beside = const {},
  });

  final String text;

  /// ●見出し（名前）の右に添えるもの。文章に無い、アプリだけの情報（防御点など）を、関わる見出しに付ける。
  final Map<String, Widget> beside;
  final bool Function(CharacterTap tap)? canTap;
  final ValueChanged<CharacterTap>? onTap;

  /// 押せる札の中の文字と、押せない文字の左端をそろえるための字下げ（札の左の余白と同じ幅）。
  /// この部品を載せるカードは、左の余白をこの分だけ狭くする。
  static const double inset = 8;

  static final _label = RegExp(r'【([^】]+)】');
  static final _item = RegExp(r'^《([^》]+)》(.*)$');

  /// 《名前》の右端に置く、短い数（×3、100、10/10 など）。
  static final _count = RegExp(r'^[×+\-\d./% ]*$');

  static TextStyle get _valueStyle =>
      TextStyle(color: AppColors.ink, fontSize: 13.5, height: 1.6);
  static TextStyle get _labelStyle => TextStyle(
    color: AppColors.raspberry,
    fontSize: 13,
    fontWeight: FontWeight.bold,
  );

  /// 押せる要素なら、押したときの動き。押せなければ null。
  VoidCallback? _tapFor(CharacterTap tap) {
    final handler = onTap;
    if (handler == null || !(canTap?.call(tap) ?? false)) return null;
    return () => handler(tap);
  }

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    var heading = '';
    for (final raw in text.replaceAll('\r\n', '\n').split('\n')) {
      final line = raw.trimRight();
      if (line.trim().isEmpty) {
        children.add(const SizedBox(height: 6));
      } else if (line.startsWith('●')) {
        heading = line.substring(1).trim();
        children.add(
          _Heading(
            heading,
            onTap: _tapFor(CharacterTap(heading: heading)),
            beside: beside[heading],
          ),
        );
      } else if (line.startsWith('✥')) {
        children.add(_Chip(line.substring(1)));
      } else if (line.startsWith('――')) {
        children.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(inset, 4, 0, 4),
            child: Text(
              line,
              style: TextStyle(
                color: AppColors.inkSoft,
                fontSize: 12.5,
                height: 1.6,
              ),
            ),
          ),
        );
      } else if (_item.hasMatch(line)) {
        final m = _item.firstMatch(line)!;
        children.add(_ItemRow(name: m.group(1)!, rest: m.group(2)!.trim()));
      } else if (_label.hasMatch(line)) {
        children.add(_labelLine(line, heading));
      } else {
        children.add(_listLine(line, heading));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }

  /// 【ラベル】値 の並んだ行。項目ごとに分けて並べる（押せる項目は札にする）。
  Widget _labelLine(String line, String heading) {
    final matches = CharacterTextView._label.allMatches(line).toList();
    final parts = <(String, String)>[];
    for (var i = 0; i < matches.length; i++) {
      final end = i + 1 < matches.length ? matches[i + 1].start : line.length;
      var value = line.substring(matches[i].end, end).trim();
      if (value.endsWith(','))
        value = value.substring(0, value.length - 1).trim();
      parts.add((matches[i].group(1)!, value));
    }
    final taps = [
      for (final (label, value) in parts)
        _tapFor(CharacterTap(heading: heading, label: label, value: value)),
    ];
    if (taps.every((t) => t == null)) {
      return parts.length > 1 && matches.first.start == 0
          ? _LabelColumns(parts)
          : _LabelLine(line);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          if (matches.first.start > 0)
            Text(
              line.substring(0, matches.first.start).trim(),
              style: _valueStyle,
            ),
          for (var i = 0; i < parts.length; i++)
            _TapTarget(
              onTap: taps[i],
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '${parts[i].$1}  ', style: _labelStyle),
                    parts[i].$2.isEmpty && taps[i] != null
                        ? TextSpan(
                            text: 'なし',
                            style: TextStyle(color: AppColors.inkSoft),
                          )
                        : TextSpan(text: parts[i].$2),
                  ],
                  style: _valueStyle,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// 見出しの下の「A, B, C」の一覧。押せる要素があれば、要素ごとの札に分けて並べる。
  Widget _listLine(String line, String heading) {
    final entries = [
      for (final part in line.split(','))
        if (part.trim().isNotEmpty) part.trim(),
    ];
    final taps = [
      for (final entry in entries)
        _tapFor(CharacterTap(heading: heading, value: entry)),
    ];
    if (taps.every((t) => t == null)) return _LabelLine(line);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (var i = 0; i < entries.length; i++)
            _TapTarget(
              onTap: taps[i],
              child: Text(entries[i], style: _valueStyle),
            ),
        ],
      ),
    );
  }
}

/// 押せる要素の札。押せないものは、ふつうの文字と同じに出す（左端は札の中の文字にそろえる）。
class _TapTarget extends StatelessWidget {
  const _TapTarget({required this.onTap, required this.child});

  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tap = onTap;
    if (tap == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(CharacterTextView.inset, 1, 0, 1),
        child: child,
      );
    }
    return Material(
      color: AppColors.blush.withValues(alpha: 0.38),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: tap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(CharacterTextView.inset, 1, 6, 1),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: child),
              const SizedBox(width: 4),
              Icon(
                Icons.edit_rounded,
                size: 12,
                color: AppColors.raspberry.withValues(alpha: 0.6),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, {this.onTap, this.beside});

  final Widget? beside;

  final String title;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      color: AppColors.raspberry,
      fontSize: 14,
      fontWeight: FontWeight.bold,
    );
    final tap = onTap;
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: Row(
        children: [
          if (tap == null)
            Padding(
              padding: const EdgeInsets.only(left: CharacterTextView.inset),
              child: Text(title, style: style),
            )
          else
            // 見出しを押すと、その一覧をまとめて変える窓を開く（空の一覧にも付け足せる）。
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: tap,
              child: Container(
                padding: const EdgeInsets.fromLTRB(
                  CharacterTextView.inset,
                  1,
                  6,
                  1,
                ),
                decoration: BoxDecoration(
                  color: AppColors.blush.withValues(alpha: 0.38),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title, style: style),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.edit_rounded,
                      size: 13,
                      color: AppColors.raspberry.withValues(alpha: 0.7),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(width: 8),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => Row(
                children: [
                  Expanded(
                    child: Divider(color: AppColors.blush, thickness: 1.2),
                  ),
                  if (beside case final note?) ...[
                    const SizedBox(width: 8),
                    // 狭い画面では、はみ出さないように縮める
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: box.maxWidth - 8),
                      child: FittedBox(fit: BoxFit.scaleDown, child: note),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(top: 4, bottom: 2),
        padding: const EdgeInsets.symmetric(
          horizontal: CharacterTextView.inset,
          vertical: 2,
        ),
        decoration: BoxDecoration(
          color: AppColors.blush.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(color: AppColors.ink, fontSize: 11.5),
        ),
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.name, required this.rest});

  final String name;
  final String rest;

  @override
  Widget build(BuildContext context) {
    // 食事セット効果や占い効果のように説明が続くものは、左右に分けず、続けて折り返す
    if (!CharacterTextView._count.hasMatch(rest)) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(CharacterTextView.inset, 1, 0, 1),
        child: Text.rich(
          TextSpan(
            style: CharacterTextView._valueStyle,
            children: [
              TextSpan(
                text: '《$name》',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              TextSpan(text: rest),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(CharacterTextView.inset, 3, 0, 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              name,
              style: CharacterTextView._valueStyle.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          if (rest.isNotEmpty)
            Text(
              rest,
              style: TextStyle(
                color: AppColors.raspberry,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
        ],
      ),
    );
  }
}

/// 1行にいくつも並ぶ【ラベル】値（能力値Bの「【生命】5【精神】5…」など）。
/// 短いうちは等間隔の列にして上下の行とそろえ、長いものは詰めずに次の行へ送る。
class _LabelColumns extends StatelessWidget {
  const _LabelColumns(this.parts);

  final List<(String, String)> parts;

  static const double _gap = 12;

  /// 広い画面で、列のあいだが空きすぎないようにする。
  static const double _widest = 130;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(CharacterTextView.inset, 1, 0, 1),
    child: LayoutBuilder(
      builder: (context, box) {
        final column = (box.maxWidth / parts.length).floorToDouble().clamp(
          0.0,
          _widest,
        );
        return Wrap(
          children: [
            for (final (label, value) in parts)
              ConstrainedBox(
                constraints: BoxConstraints(minWidth: column),
                child: Padding(
                  padding: const EdgeInsets.only(right: _gap),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '$label  ',
                          style: CharacterTextView._labelStyle,
                        ),
                        TextSpan(text: value),
                      ],
                      style: CharacterTextView._valueStyle,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

/// 【ラベル】値 を行の中で色分けする。
class _LabelLine extends StatelessWidget {
  const _LabelLine(this.line);

  final String line;

  @override
  Widget build(BuildContext context) {
    final spans = <InlineSpan>[];
    var last = 0;
    for (final m in CharacterTextView._label.allMatches(line)) {
      if (m.start > last)
        spans.add(TextSpan(text: line.substring(last, m.start)));
      spans.add(
        TextSpan(text: '${m.group(1)}  ', style: CharacterTextView._labelStyle),
      );
      last = m.end;
    }
    if (last < line.length) spans.add(TextSpan(text: line.substring(last)));
    return Padding(
      padding: const EdgeInsets.fromLTRB(CharacterTextView.inset, 1, 0, 1),
      child: Text.rich(
        TextSpan(style: CharacterTextView._valueStyle, children: spans),
      ),
    );
  }
}
