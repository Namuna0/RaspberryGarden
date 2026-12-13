import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_theme.dart';
import '../data/data_text_view.dart';

/// キャラクター作成の画面の部品（見出し・花びらの選択チップ・数の入力欄・詳しく見る窓）。

/// 白いカードに、花の印の見出しを付けたまとまり。
class CreationSection extends StatelessWidget {
  const CreationSection({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.hint,
  });

  final String title;
  final Widget child;

  /// 見出しの右（数のバッジなど）。
  final Widget? trailing;

  /// 見出しの下の淡い説明。
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.blush, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.local_florist_rounded,
                size: 18,
                color: AppColors.raspberry,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          if (hint case final hint?) ...[
            const SizedBox(height: 4),
            Text(
              hint,
              style: const TextStyle(
                color: AppColors.inkSoft,
                fontSize: 12.5,
                height: 1.5,
              ),
            ),
          ],
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

/// 「3/7」のような数のバッジ。上限を超えたら赤くする。
class CountBadge extends StatelessWidget {
  const CountBadge({super.key, required this.count, required this.max});

  final int count;
  final int max;

  @override
  Widget build(BuildContext context) {
    final over = count > max;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: over
            ? AppColors.danger.withValues(alpha: 0.12)
            : AppColors.blush.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '$count/$max',
        style: TextStyle(
          color: over ? AppColors.danger : AppColors.raspberry,
          fontSize: 12.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

/// 花びらのような丸い選択チップ。選ぶと苺色のグラデーションになる。
class PetalChip extends StatelessWidget {
  const PetalChip({
    super.key,
    required this.label,
    required this.selected,
    this.onTap,
    this.onLongPress,
    this.sub,
    this.enabled = true,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  /// 長押し（詳しく見る）。
  final VoidCallback? onLongPress;

  /// 名前の下の小さな説明（ボーナスなど）。
  final String? sub;
  final bool enabled;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final fg = selected
        ? Colors.white
        : (enabled ? AppColors.ink : AppColors.inkSoft.withValues(alpha: 0.7));
    return Opacity(
      opacity: enabled || selected ? 1 : 0.55,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: enabled || selected ? onTap : null,
          onLongPress: onLongPress,
          child: Ink(
            padding: EdgeInsets.symmetric(
              horizontal: 14,
              vertical: sub == null ? 8 : 7,
            ),
            decoration: selected
                ? BoxDecoration(
                    gradient: AppColors.gradient,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.raspberry.withValues(alpha: 0.25),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  )
                : BoxDecoration(
                    color: AppColors.cream,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.blush, width: 1.5),
                  ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 15, color: fg),
                      const SizedBox(width: 4),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        style: TextStyle(
                          color: fg,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                if (sub case final sub? when sub.isNotEmpty)
                  Text(
                    sub,
                    style: TextStyle(
                      color: selected
                          ? Colors.white.withValues(alpha: 0.9)
                          : AppColors.inkSoft,
                      fontSize: 11.5,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 数の入力欄。外から値が変わったら（入力中でなければ）表示も直す。
class NumberCell extends StatefulWidget {
  const NumberCell({
    super.key,
    required this.value,
    required this.onChanged,
    this.width = 64,
    this.warn = false,
    this.label,
  });

  final int? value;
  final ValueChanged<int?> onChanged;
  final double width;

  /// 範囲の外など、気を付けてほしい値のとき赤い枠にする。
  final bool warn;

  /// 読み上げ・テスト用の名前。
  final String? label;

  @override
  State<NumberCell> createState() => _NumberCellState();
}

class _NumberCellState extends State<NumberCell> {
  late final _ctrl = TextEditingController(
    text: widget.value?.toString() ?? '',
  );
  final _focus = FocusNode();

  @override
  void didUpdateWidget(NumberCell old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus && int.tryParse(_ctrl.text) != widget.value) {
      _ctrl.text = widget.value?.toString() ?? '';
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.warn ? AppColors.danger : AppColors.blush;
    OutlineInputBorder border(Color c, double w) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: c, width: w),
    );
    return SizedBox(
      width: widget.width,
      child: Semantics(
        label: widget.label,
        child: TextField(
          controller: _ctrl,
          focusNode: _focus,
          textAlign: TextAlign.center,
          keyboardType: const TextInputType.numberWithOptions(signed: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^-?\d{0,5}')),
          ],
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: AppColors.cream,
            hintText: '–',
            hintStyle: const TextStyle(color: AppColors.inkSoft),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 4,
              vertical: 9,
            ),
            enabledBorder: border(color, 1.5),
            focusedBorder: border(AppColors.raspberry, 2),
          ),
          onChanged: (text) => widget.onChanged(int.tryParse(text)),
        ),
      ),
    );
  }
}

/// HP・SP などの小さな丸いバッジ。
class ResourceBadge extends StatelessWidget {
  const ResourceBadge({super.key, required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.blush.withValues(alpha: 0.9), Colors.white],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white, width: 1.5),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.inkSoft,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            '$value',
            style: const TextStyle(
              color: AppColors.raspberry,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

/// データの文章を下から出す窓で見せる（種族・クラス・スキル・ライフパスの詳しい説明）。
Future<void> showCreationDetail(
  BuildContext context,
  String name,
  Future<String?> Function(String) load,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => SafeArea(
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(sheetContext).size.height * 0.75,
        ),
        margin: const EdgeInsets.all(8),
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
        decoration: glassCard(radius: 24, opacity: 0.97),
        child: FutureBuilder<String?>(
          future: load(name),
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const SizedBox(
                height: 120,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final text = snap.data;
            return SingleChildScrollView(
              child: text == null
                  ? Text(
                      snap.hasError
                          ? '《$name》の説明を読み込めませんでした。'
                          : '《$name》の説明は見つかりませんでした。',
                      style: const TextStyle(color: AppColors.inkSoft),
                    )
                  : DataTextView(text: text),
            );
          },
        ),
      ),
    ),
  );
}

/// 苺色のグラデーションの大きな丸いボタン。
class GradientPillButton extends StatelessWidget {
  const GradientPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          height: 50,
          decoration: BoxDecoration(
            gradient: AppColors.gradient,
            borderRadius: BorderRadius.circular(25),
            boxShadow: [
              BoxShadow(
                color: AppColors.raspberry.withValues(alpha: 0.3),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(25),
            onTap: onPressed,
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, color: Colors.white, size: 20),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 白いガラスの丸いボタン（戻るなど）。
class GlassPillButton extends StatelessWidget {
  const GlassPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onPressed == null ? 0.5 : 1,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          height: 50,
          decoration: glassCard(radius: 25, opacity: 0.95),
          child: InkWell(
            borderRadius: BorderRadius.circular(25),
            onTap: onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, color: AppColors.raspberry, size: 20),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    label,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
