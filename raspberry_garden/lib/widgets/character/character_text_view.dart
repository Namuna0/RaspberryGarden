import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

/// キャラクターの文章を見やすく表示する。
/// ●見出し、【項目】（ラベル＋値）、《名前》×数（名前と数を左右に分ける）、✥ページ、―― のフレーバー。
class CharacterTextView extends StatelessWidget {
  const CharacterTextView({super.key, required this.text});

  final String text;

  static final _label = RegExp(r'【([^】]+)】');
  static final _item = RegExp(r'^《([^》]+)》(.*)$');

  static const _valueStyle = TextStyle(color: AppColors.ink, fontSize: 13.5, height: 1.6);
  static const _labelStyle = TextStyle(color: AppColors.raspberry, fontSize: 13, fontWeight: FontWeight.bold);

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (final raw in text.replaceAll('\r\n', '\n').split('\n')) {
      final line = raw.trimRight();
      if (line.trim().isEmpty) {
        children.add(const SizedBox(height: 6));
      } else if (line.startsWith('●')) {
        children.add(_Heading(line.substring(1)));
      } else if (line.startsWith('✥')) {
        children.add(_Chip(line.substring(1)));
      } else if (line.startsWith('――')) {
        children.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(line, style: const TextStyle(color: AppColors.inkSoft, fontSize: 12.5, height: 1.6)),
        ));
      } else if (_item.hasMatch(line)) {
        final m = _item.firstMatch(line)!;
        children.add(_ItemRow(name: m.group(1)!, rest: m.group(2)!.trim()));
      } else {
        children.add(_LabelLine(line));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: Row(
        children: [
          Text(title, style: const TextStyle(color: AppColors.raspberry, fontSize: 14, fontWeight: FontWeight.bold)),
          const SizedBox(width: 8),
          const Expanded(child: Divider(color: AppColors.blush, thickness: 1.2)),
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
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: AppColors.blush.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(10)),
        child: Text(label, style: const TextStyle(color: AppColors.ink, fontSize: 11.5)),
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(name, style: CharacterTextView._valueStyle.copyWith(fontWeight: FontWeight.bold)),
          ),
          if (rest.isNotEmpty)
            Text(rest, style: const TextStyle(color: AppColors.raspberry, fontSize: 13, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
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
      if (m.start > last) spans.add(TextSpan(text: line.substring(last, m.start)));
      spans.add(TextSpan(text: '${m.group(1)}  ', style: CharacterTextView._labelStyle));
      last = m.end;
    }
    if (last < line.length) spans.add(TextSpan(text: line.substring(last)));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Text.rich(TextSpan(style: CharacterTextView._valueStyle, children: spans)),
    );
  }
}
