import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

/// データの文章の1行の種類。
enum DataLineKind {
  /// データの題名（《名前》だけの、はじめの行）。
  title,

  /// 中に書かれたスキルなどの名前（《名前》だけの行で、すぐ下に〈カテゴリー〉か【項目】が続く）。
  name,

  /// ●項目
  bullet,

  /// 【項目】の行
  label,

  /// 〈カテゴリー, カテゴリー〉
  categories,

  /// ―― の線と、その後ろの説明文
  divider,
  flavor,

  /// 空の行と、そのほかの行（品物・行き先・試験など、《》で始まる行も含む）
  blank,
  plain,
}

/// データブロックの文章を、行の種類ごとに飾って表示する。
/// 題名の《名前》だけを見出しにし、〈カテゴリー〉はチップ、【項目】は苺色のラベル、―― の後ろはフレーバーとして淡く表示する。
class DataTextView extends StatelessWidget {
  const DataTextView({super.key, required this.text});

  final String text;

  // 「地域：《名前》」「《名前》2nd」。1行に《》が2つ以上あるものや、「：説明」が続くものは名前だけの行ではない
  static final _title = RegExp(
    r'^(?:([^《》【】●・\-][^《》【】]*)：)?《([^《》]+)》([^《》：×]{0,12})$',
  );
  static final _name = RegExp(r'^(?:●([^《》：]+)：)?《([^《》]+)》$');
  static final _label = RegExp(r'^【([^】]+)】(.*)$');
  static final _quoted = RegExp(r'《[^《》]*》');

  // 説明文の終わり。空の行のあとの施設（✥ ✣ ◆）・●項目・【項目】と、続きの出目（- 80～100：）
  static final _section = RegExp(r'^[✥✣◆●【]');
  static final _dice = RegExp(r'^- [\d～]+(?:以上|以下)?：');

  /// 文章を行に分け、それぞれの種類を決める。
  @visibleForTesting
  static List<(DataLineKind, String)> linesOf(String text) {
    final lines = [
      for (final l in text.replaceAll('\r\n', '\n').split('\n')) l.trimRight(),
    ];
    final result = <(DataLineKind, String)>[];
    String? title;
    var flavor = false;
    var afterBlank = true;
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final next = i + 1 < lines.length ? lines[i + 1] : '';
      final kind = () {
        if (line.trim().isEmpty) return DataLineKind.blank;
        if (line.startsWith('――')) return DataLineKind.divider;
        // 題名は、はじめの行。同じ名前のデータが続けて出るときは、その題名も（空の行で区切られている）
        final named = afterBlank ? _title.firstMatch(line)?.group(2) : null;
        if (named != null &&
            (title == null
                ? result.every((r) => r.$1 == DataLineKind.blank)
                : named == title)) {
          title = named;
          return DataLineKind.title;
        }
        if (_name.hasMatch(line) &&
            (next.startsWith('〈') || next.startsWith('【')))
          return DataLineKind.name;
        if (flavor &&
            !(afterBlank && _section.hasMatch(line)) &&
            !_dice.hasMatch(line))
          return DataLineKind.flavor;
        if (line.startsWith('●')) return DataLineKind.bullet;
        if (line.startsWith('〈') && line.endsWith('〉'))
          return DataLineKind.categories;
        if (_label.hasMatch(line)) return DataLineKind.label;
        return DataLineKind.plain;
      }();
      if (kind != DataLineKind.blank)
        flavor = kind == DataLineKind.divider || kind == DataLineKind.flavor;
      afterBlank = kind == DataLineKind.blank;
      result.add((kind, line));
    }
    return result;
  }

  static TextStyle get _body =>
      TextStyle(color: AppColors.ink, fontSize: 13.5, height: 1.6);
  static TextStyle get _strong =>
      TextStyle(color: AppColors.raspberry, fontWeight: FontWeight.bold);

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (final (kind, line) in linesOf(text)) {
      if (kind == DataLineKind.title && children.isNotEmpty)
        children.add(const SizedBox(height: 12));
      children.add(_line(kind, line));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }

  Widget _line(DataLineKind kind, String line) {
    switch (kind) {
      case DataLineKind.blank:
        return const SizedBox(height: 8);
      case DataLineKind.divider:
        return const _FlowerDivider();
      case DataLineKind.title:
        final m = _title.firstMatch(line)!;
        return _Title(
          region: m.group(1) ?? '',
          name: m.group(2)!,
          suffix: m.group(3)!,
        );
      case DataLineKind.name:
        final m = _name.firstMatch(line)!;
        return Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 3),
          child: Text.rich(
            TextSpan(
              children: [
                if (m.group(1) case final group?)
                  TextSpan(
                    text: '$group  ',
                    style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
                  ),
                TextSpan(text: m.group(2)),
              ],
            ),
            // 題名より小さく、本文より少しだけ大きい
            style: _strong.copyWith(fontSize: 14.5, height: 1.5),
          ),
        );
      case DataLineKind.flavor:
        return Text(
          line,
          style: TextStyle(color: AppColors.inkSoft, fontSize: 13, height: 1.7),
        );
      case DataLineKind.categories:
        return _Categories(
          values: line.substring(1, line.length - 1).split(RegExp(r',\s*')),
        );
      case DataLineKind.label:
        final m = _label.firstMatch(line)!;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '${m.group(1)}  ', style: _strong),
                TextSpan(text: m.group(2)),
              ],
            ),
            style: _body,
          ),
        );
      case DataLineKind.bullet:
        return Text(line, style: _body.copyWith(fontWeight: FontWeight.bold));
      case DataLineKind.plain:
        // 品物や行き先の並び（《》で始まる行）は、大きさを変えずに名前だけ色を付ける
        return line.startsWith('《')
            ? Text.rich(_colored(line), style: _body)
            : Text(line, style: _body);
    }
  }

  static TextSpan _colored(String line) {
    final spans = <TextSpan>[];
    var last = 0;
    for (final m in _quoted.allMatches(line)) {
      if (m.start > last)
        spans.add(TextSpan(text: line.substring(last, m.start)));
      spans.add(TextSpan(text: m.group(0), style: _strong));
      last = m.end;
    }
    if (last < line.length) spans.add(TextSpan(text: line.substring(last)));
    return TextSpan(children: spans);
  }
}

/// データの題名。
class _Title extends StatelessWidget {
  const _Title({
    required this.region,
    required this.name,
    required this.suffix,
  });

  final String region;
  final String name;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    return Padding(
      // 右上のコピーのボタンに重ならないようにする
      padding: const EdgeInsets.only(right: 20, bottom: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (region.isNotEmpty)
            Text(
              region,
              style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
            ),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '✿ ',
                  style: TextStyle(color: AppColors.raspberryLight),
                ),
                TextSpan(text: name),
                if (suffix.isNotEmpty)
                  TextSpan(
                    text: ' $suffix',
                    style: TextStyle(fontSize: 13, color: AppColors.inkSoft),
                  ),
              ],
            ),
            style: TextStyle(
              color: AppColors.raspberry,
              fontSize: 16.5,
              fontWeight: FontWeight.bold,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _Categories extends StatelessWidget {
  const _Categories({required this.values});

  final List<String> values;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          for (final v in values.where((v) => v.trim().isNotEmpty))
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.blush.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                v.trim(),
                style: TextStyle(color: AppColors.ink, fontSize: 11.5),
              ),
            ),
        ],
      ),
    );
  }
}

class _FlowerDivider extends StatelessWidget {
  const _FlowerDivider();

  @override
  Widget build(BuildContext context) {
    final line = Expanded(
      child: Divider(color: AppColors.blush, thickness: 1.2),
    );
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          line,
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              '❀',
              style: TextStyle(color: AppColors.raspberryLight, fontSize: 14),
            ),
          ),
          line,
        ],
      ),
    );
  }
}
