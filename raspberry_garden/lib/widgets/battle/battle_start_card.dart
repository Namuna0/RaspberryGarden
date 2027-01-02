import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../navigation/app_section.dart';
import '../../theme/app_theme.dart';
import '../garden_ornament.dart';
import 'battle_controls.dart';
import 'battle_cut_in.dart';

/// 戦闘が無いときの入口。エリア名を入れると、参加者を集める画面になる（?enc エリア名）。
class BattleStartCard extends StatefulWidget {
  const BattleStartCard({
    super.key,
    required this.onStart,
  });

  /// 入力したエリア名で探索を始める。
  final ValueChanged<String> onStart;

  @override
  State<BattleStartCard> createState() => _BattleStartCardState();
}

class _BattleStartCardState extends State<BattleStartCard> {
  final _areaCtrl = TextEditingController();

  @override
  void dispose() {
    _areaCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final area = _areaCtrl.text.trim();
    if (area.isEmpty) return;
    _areaCtrl.clear();
    widget.onStart(area);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 420),
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              decoration: descriptionCard(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        AppSection.battle.icon,
                        size: 18,
                        color: AppColors.raspberry,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '戦闘を始める',
                        style: TextStyle(
                          color: AppColors.raspberry,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'エリア名を入れて「探索を始める」を押すと、\n参加者を集める画面になります。\n（先にログインしたキャラクターで参加します）',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.inkSoft,
                      fontSize: 12.5,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.blush, width: 1.5),
                    ),
                    child: TextField(
                      controller: _areaCtrl,
                      textInputAction: TextInputAction.go,
                      onSubmitted: (_) => _submit(),
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 14,
                      ),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        hintText: '例：アルゼーペン近郊',
                        hintStyle: TextStyle(color: AppColors.inkSoft),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  BattlePillButton(
                    label: '探索を始める',
                    style: 'primary',
                    onTap: _submit,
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

/// 戦闘のあいだ（前の戦闘が終わり、次の遭遇の前）の画面。続きの進行は冒険の画面で行う。
class BattleBetweenCard extends StatelessWidget {
  const BattleBetweenCard({
    super.key,
    required this.status,
    this.onOpenAdventure,
  });

  final BattleStatus status;

  /// 冒険の画面を開く。
  final VoidCallback? onOpenAdventure;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      constraints: const BoxConstraints(maxWidth: 420),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: descriptionCard(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            [
              '探索を進めています',
              if (status.progress.isNotEmpty) status.progress,
            ].join('\n'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.raspberry,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '戦闘は終わりました。\n冒険の画面で、探索の続き（進行）を進めてください。',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.inkSoft,
              fontSize: 12.5,
              height: 1.6,
            ),
          ),
          if (onOpenAdventure != null) ...[
            const SizedBox(height: 12),
            BattlePillButton(
              label: '冒険の画面へ',
              style: 'primary',
              onTap: onOpenAdventure,
            ),
          ],
        ],
      ),
    ),
  );
}

/// 参加者を集めているあいだ、戦場の上に重ねる進行ロールの帯。何回目に何があったかを1行に並べ、
/// データベースに記録した内容を下に添える（キャラクターの頭の上の空きに収まる高さにする）。押すと、全部の内容（[BattleGatherBoard]）を窓で見せる。
class BattleRollStrip extends StatelessWidget {
  const BattleRollStrip({
    super.key,
    required this.rolls,
    this.records = const [],
  });

  final List<BattleProgressRoll> rolls;
  final List<String> records;

  Widget _chip(BattleProgressRoll r) => Opacity(
    opacity: r.done ? .55 : 1,
    child: Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: r.now ? AppColors.blush : Colors.white.withValues(alpha: .7),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '${r.step}回目 ${r.encounter
            ? '遭遇'
            : r.empty
            ? 'なし'
            : '出来事'}',
        style: TextStyle(
          color: AppColors.ink,
          fontSize: 11,
          height: 1.3,
          fontWeight: r.now ? FontWeight.w900 : FontWeight.w500,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Center(
    heightFactor: 1,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => showDialog<void>(
        context: context,
        barrierColor: AppColors.scrim,
        builder: (context) => Dialog(
          backgroundColor: AppColors.dialog,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          clipBehavior: Clip.antiAlias,
          child: GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: BattleGatherBoard(rolls: rolls, records: records),
          ),
        ),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: descriptionCard(radius: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final r in rolls) _chip(r),
                  Icon(
                    Icons.unfold_more_rounded,
                    size: 15,
                    color: AppColors.raspberry,
                    semanticLabel: '進行ロールの内容を見る',
                  ),
                ],
              ),
            ),
            if (records.isNotEmpty)
              Text(
                '記録：${records.join('／')}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.inkSoft,
                  fontSize: 10.5,
                  height: 1.5,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// 進行ロールの一覧と、記録した内容（[BattleRollStrip] を押したときの窓）。
class BattleGatherBoard extends StatelessWidget {
  const BattleGatherBoard({
    super.key,
    required this.rolls,
    this.records = const [],
  });

  final List<BattleProgressRoll> rolls;

  /// ここまでの進行ロールで、データベースに記録した内容。
  final List<String> records;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(maxWidth: 420),
    padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
    decoration: descriptionCard(radius: 16),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 8, bottom: 2),
          child: Text(
            '進行ロール',
            style: TextStyle(
              color: AppColors.raspberry,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        BattleRollBoard(rolls: rolls),
        if (records.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 2),
            child: Text(
              '記録した内容\n${records.join('\n')}',
              maxLines: 6,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.inkSoft,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ),
      ],
    ),
  );
}

/// 参加者を集めているあいだ、戦場の中（並びの下）に出すボタン（押せるものだけ）。
/// 画面の下の欄は、スキルやアイテムの宣言だけに使う。どちらも押せない人には、待っていることを伝える。
class BattleGatherButtons extends StatelessWidget {
  const BattleGatherButtons({
    super.key,
    this.onJoin,
    this.onStart,
    this.busy = false,
  });

  final VoidCallback? onJoin;
  final VoidCallback? onStart;

  /// 送った操作の返事を待っているあいだ。
  final bool busy;

  /// 上下の余白を含めた高さ（戦場は、この高さをいつも下に空けておく）。
  static const height = 66.0;

  @override
  Widget build(BuildContext context) {
    // 送っているあいだも、押したボタンの場所と大きさを変えない
    final (label, onTap) = onJoin != null
        ? ('参加', onJoin)
        : onStart != null
        ? ('戦闘開始', onStart)
        : ('開始を待っています', null);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: BattleGrandButton(
            label: busy ? '処理中…' : label,
            onTap: busy ? null : onTap,
          ),
        ),
      ),
    );
  }
}

/// 戦場の中に置く、大きなボタン（戦闘開始・参加）。淡い縁と小さな花で、下の欄の宣言のボタンと見分けられるようにする。
class BattleGrandButton extends StatelessWidget {
  const BattleGrandButton({super.key, required this.label, this.onTap});

  final String label;

  /// null のときは押せない（薄く表示する）。
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(27);
    return Opacity(
      opacity: onTap == null ? .55 : 1,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          height: 54,
          decoration: BoxDecoration(
            gradient: AppColors.gradient,
            borderRadius: shape,
            // 縁は、ボタンの桃色になじむ、白に近い淡い色にする
            border: Border.all(
              color: Color.lerp(AppColors.blush, Colors.white, .45)!,
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.raspberry.withValues(alpha: .35),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: InkWell(
            borderRadius: shape,
            onTap: onTap,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const _Bloom(),
                const SizedBox(width: 12),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: TextStyle(
                        fontFamily: 'KaiseiDecol',
                        fontFamilyFallback: const [AppTheme.fontFamily],
                        color: AppColors.onAccent,
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                const _Bloom(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// ボタンの文字の横の、小さな花。
class _Bloom extends StatelessWidget {
  const _Bloom();

  @override
  Widget build(BuildContext context) =>
      const SizedBox.square(dimension: 20, child: CustomPaint(painter: _BloomPainter()));
}

class _BloomPainter extends CustomPainter {
  const _BloomPainter();

  @override
  void paint(Canvas canvas, Size size) =>
      paintGardenFlower(canvas, size.center(Offset.zero), size.width / 2);

  @override
  bool shouldRepaint(_BloomPainter old) => false;
}
