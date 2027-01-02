import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../battle/battle_field.dart';

/// エリアの大きな絵。地方と印（町・季節など）、エリアの名前を重ねる。
class AreaHero extends StatelessWidget {
  const AreaHero({
    super.key,
    required this.name,
    this.region = '',
    this.mark,
    this.note = '',
  });

  /// エリアの名前（空なら、現在地が未登録の案内を出す）。
  final String name;
  final String region;

  /// 地方の隣の印（町・フィールド・季節など）。filled は苺色。
  final ({IconData icon, String label, bool filled})? mark;

  /// 名前の下の一言。
  final String note;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 232,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: [
          BoxShadow(
            color: AppColors.raspberry.withValues(alpha: 0.22),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 読み込んでいる間と、絵が無いときは何も出さない（戦場の絵だと、別のエリアに居るように見える）
            ColoredBox(color: AppColors.cream),
            AreaPicture(area: name, placeholder: const SizedBox.expand()),
            // 下に向かって、ローズ色にとける
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0, 0.45, 1],
                  colors: [
                    Colors.white.withValues(alpha: 0.05),
                    AppColors.raspberry.withValues(alpha: 0.10),
                    AppColors.ink.withValues(alpha: 0.78),
                  ],
                ),
              ),
            ),
            const Positioned(top: 18, right: 22, child: _Sparkle(size: 18)),
            const Positioned(top: 46, right: 52, child: _Sparkle(size: 11)),
            const Positioned(top: 30, right: 82, child: _Sparkle(size: 8)),
            Positioned(
              top: 14,
              left: 14,
              right: 100,
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (region.isNotEmpty)
                    _HeroChip(icon: Icons.place_rounded, label: region),
                  if (mark case final m?)
                    _HeroChip(icon: m.icon, label: m.label, filled: m.filled),
                ],
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name.isEmpty ? '現在地が未登録です' : name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      height: 1.25,
                      shadows: [
                        Shadow(color: Color(0x996B3449), blurRadius: 10),
                      ],
                    ),
                  ),
                  if (note.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      note,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.92),
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        shadows: const [
                          Shadow(color: Color(0x996B3449), blurRadius: 6),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Sparkle extends StatelessWidget {
  const _Sparkle({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Icon(
    Icons.auto_awesome,
    size: size,
    color: Colors.white.withValues(alpha: 0.9),
    shadows: [
      Shadow(
        color: AppColors.raspberryLight.withValues(alpha: 0.9),
        blurRadius: 8,
      ),
    ],
  );
}

class _HeroChip extends StatelessWidget {
  const _HeroChip({
    required this.icon,
    required this.label,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final color = filled ? AppColors.onAccent : AppColors.raspberry;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        gradient: filled ? AppColors.gradient : null,
        color: filled ? null : Colors.white.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white, width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: filled ? AppColors.onAccent : AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// 冒険・農地の画面の、紙面のカード。
class AreaCard extends StatelessWidget {
  const AreaCard({super.key, required this.child});

  /// 縦に並べるカードのあいだの余白。
  static const double gap = 12;

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
    decoration: descriptionCard(radius: 24),
    child: child,
  );
}

/// カードの見出し（丸い印と題）。
class SectionTitle extends StatelessWidget {
  const SectionTitle({
    super.key,
    required this.icon,
    required this.title,
    this.color,
    this.trailing,
  });

  final IconData icon;
  final String title;

  /// 印の色（無ければ、スキンのボタンの色）。
  final Color? color;
  Color get _color => color ?? AppColors.raspberry;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: _color.withValues(alpha: 0.16),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 17, color: _color),
      ),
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
      ?trailing,
    ],
  );
}

/// エリア全体のルール（エリア効果・治安レベル・環境効果など）。
class AreaRulesCard extends StatelessWidget {
  const AreaRulesCard({
    super.key,
    required this.rules,
    this.icon = Icons.info_rounded,
    this.title = 'エリアの情報',
  });

  final IconData icon;
  final String title;

  final List<({String name, String text})> rules;

  @override
  Widget build(BuildContext context) => AreaCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(icon: icon, title: title),
        for (final rule in rules) ...[
          const SizedBox(height: 10),
          if (rule.name.isNotEmpty)
            Text(
              '【${rule.name}】',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.raspberry,
              ),
            ),
          if (rule.text.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                rule.text,
                style: TextStyle(
                  fontSize: 13.5,
                  color: AppColors.ink,
                  height: 1.6,
                ),
              ),
            ),
        ],
      ],
    ),
  );
}

/// エリアの説明の文章。
class AreaFlavorCard extends StatelessWidget {
  const AreaFlavorCard({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => AreaCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle(icon: Icons.menu_book_rounded, title: 'このエリアについて'),
        const SizedBox(height: 10),
        Text(
          text,
          style: TextStyle(fontSize: 13.5, color: AppColors.ink, height: 1.75),
        ),
      ],
    ),
  );
}

/// カードの中の、白い枠の1件（施設・納屋など）。丸い印と名前の下に、中身を並べる。
class AreaTile extends StatelessWidget {
  const AreaTile({
    super.key,
    required this.icon,
    required this.title,
    this.children = const [],
  });

  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.blush),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                gradient: AppColors.gradient,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 15, color: AppColors.onAccent),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.ink,
                ),
              ),
            ),
          ],
        ),
        ...children,
      ],
    ),
  );
}

/// 施設の行動のボタン。宣言できるもの（行き先も）は苺色。宣言の一覧に無いものは白で、押すと説明が開く。長い名前は折り返す。
class AreaActionButton extends StatelessWidget {
  const AreaActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.declarable = true,
    this.tooltip,
  });

  final String label;

  /// 長く押したとき・マウスを重ねたときの説明（無ければ、宣言か説明かを出す）。
  final String? tooltip;
  final IconData icon;

  /// 押した先で宣言できる行動か（false は、説明を開くだけ）。
  final bool declarable;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final Color fg = declarable ? AppColors.raspberry : AppColors.inkSoft;
    final text = Text(
      label,
      softWrap: true,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: declarable ? FontWeight.bold : FontWeight.normal,
        color: AppColors.ink,
        height: 1.35,
      ),
    );
    final body = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: declarable
            ? AppColors.blush.withValues(alpha: enabled ? 0.55 : 0.3)
            : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: declarable
              ? AppColors.raspberry.withValues(alpha: enabled ? 0.45 : 0.2)
              : AppColors.inkSoft.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 4),
          Flexible(child: text),
          const SizedBox(width: 2),
          Icon(
            declarable
                ? Icons.chevron_right_rounded
                : Icons.info_outline_rounded,
            size: declarable ? 15 : 13,
            color: fg,
          ),
        ],
      ),
    );
    return Tooltip(
      message: tooltip ?? (declarable ? '$labelを宣言する' : '$labelの説明を見る'),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Opacity(opacity: enabled ? 1 : 0.6, child: body),
        ),
      ),
    );
  }
}

/// 見出しの横などに出す、処理中・読み込み中の小さな印。
class BusyMark extends StatelessWidget {
  const BusyMark({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 18,
    height: 18,
    child: CircularProgressIndicator(strokeWidth: 2),
  );
}
