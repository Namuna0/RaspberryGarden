import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

/// データブロックの文章を、行の種類ごとに飾って表示する。
/// 《名前》は見出し、〈カテゴリー〉はチップ、【項目】は苺色のラベル、―― の後ろはフレーバーとして淡く表示する。
class DataTextView extends StatelessWidget {
  const DataTextView({super.key, required this.text});

  final String text;

  static final _heading = RegExp(r'^(?:(.+?)：)?《(.+)》(.*)$');
  static final _label = RegExp(r'^【([^】]+)】(.*)$');

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    var flavor = false;
    for (final raw in text.replaceAll('\r\n', '\n').split('\n')) {
      final line = raw.trimRight();
      if (line.trim().isEmpty) {
        children.add(const SizedBox(height: 8));
        continue;
      }
      if (line.startsWith('――')) {
        flavor = true;
        children.add(const _FlowerDivider());
        continue;
      }
      final heading = _heading.firstMatch(line);
      if (heading != null && !line.startsWith('【')) {
        flavor = false;
        if (children.isNotEmpty) children.add(const SizedBox(height: 12));
        children.add(_Heading(region: heading.group(1), name: heading.group(2)!, suffix: heading.group(3) ?? ''));
        continue;
      }
      if (flavor) {
        children.add(Text(line, style: const TextStyle(color: AppColors.inkSoft, fontSize: 13, height: 1.7)));
        continue;
      }
      if (line.startsWith('〈') && line.endsWith('〉')) {
        children.add(_Categories(values: line.substring(1, line.length - 1).split(RegExp(r',\s*'))));
        continue;
      }
      final label = _label.firstMatch(line);
      if (label != null) {
        children.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Text.rich(
            TextSpan(children: [
              TextSpan(
                text: '${label.group(1)}  ',
                style: const TextStyle(color: AppColors.raspberry, fontWeight: FontWeight.bold),
              ),
              TextSpan(text: label.group(2)),
            ]),
            style: const TextStyle(color: AppColors.ink, fontSize: 13.5, height: 1.6),
          ),
        ));
        continue;
      }
      final bold = line.startsWith('●');
      children.add(Text(
        line,
        style: TextStyle(
          color: AppColors.ink,
          fontSize: 13.5,
          height: 1.6,
          fontWeight: bold ? FontWeight.bold : FontWeight.normal,
        ),
      ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.region, required this.name, required this.suffix});

  final String? region;
  final String name;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (region != null && region!.isNotEmpty)
            Text(region!, style: const TextStyle(color: AppColors.inkSoft, fontSize: 12)),
          Text.rich(
            TextSpan(children: [
              const TextSpan(text: '✿ ', style: TextStyle(color: AppColors.raspberryLight)),
              TextSpan(text: name),
              if (suffix.isNotEmpty)
                TextSpan(text: ' $suffix', style: const TextStyle(fontSize: 14, color: AppColors.inkSoft)),
            ]),
            style: const TextStyle(color: AppColors.raspberry, fontSize: 19, fontWeight: FontWeight.bold, height: 1.4),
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
              child: Text(v.trim(), style: const TextStyle(color: AppColors.ink, fontSize: 11.5)),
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
    const line = Expanded(child: Divider(color: AppColors.blush, thickness: 1.2));
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          line,
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Text('❀', style: TextStyle(color: AppColors.raspberryLight, fontSize: 14)),
          ),
          line,
        ],
      ),
    );
  }
}
