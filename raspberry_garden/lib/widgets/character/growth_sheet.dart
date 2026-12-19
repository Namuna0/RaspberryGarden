import 'package:flutter/material.dart';

import '../../api/api_client.dart';
import '../../models/character_growth.dart';
import '../../pages/character_text_page.dart';
import '../../session/app_session.dart';
import '../../theme/app_theme.dart';
import '../battle/battle_controls.dart';
import 'sheet_parts.dart';

/// 成長点の割り振り。レベルアップで得た成長点を、能力値の「成長」に足す（振り戻しはできない）。
/// 残りの点・1つの能力値の上限はサーバーが求め、割り振りもサーバーが既存の ?set vit などで行う。
class GrowthSheet extends StatefulWidget {
  const GrowthSheet({
    super.key,
    required this.session,
    required this.actions,
    this.focus,
  });

  final AppSession session;
  final CharacterActions actions;

  /// 押した能力値の名前（生命など）。その行を目立たせる。
  final String? focus;

  @override
  State<GrowthSheet> createState() => _GrowthSheetState();
}

class _GrowthSheetState extends State<GrowthSheet> {
  CharacterGrowth? _growth;
  String? _error;
  bool _sending = false;

  /// 能力値のコードごとの、これから足す点。
  final Map<String, int> _add = {};

  int get _adding => _add.values.fold(0, (a, b) => a + b);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final growth = await widget.session.character.growth(
        me: widget.session.userId,
      );
      if (mounted) setState(() => _growth = growth);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      debugPrint('growth error: $e');
      if (mounted) setState(() => _error = '成長点を読めませんでした');
    }
  }

  /// その能力値に、あと何点足せるか（残りと、1つの能力値の上限）。
  int _room(CharacterGrowth g, GrowthAbility a) {
    final byLimit = g.perAbilityLimit - a.growth - (_add[a.code] ?? 0);
    final byRemaining = g.remaining - _adding;
    return byLimit < byRemaining ? byLimit : byRemaining;
  }

  void _change(String code, int delta) => setState(() {
    final next = (_add[code] ?? 0) + delta;
    if (next <= 0) {
      _add.remove(code);
    } else {
      _add[code] = next;
    }
  });

  Future<void> _allocate(CharacterGrowth g) async {
    final points = {
      for (final e in _add.entries)
        if (e.value > 0) e.key: e.value,
    };
    if (points.isEmpty) return;
    final summary = [
      for (final a in g.abilities)
        if (points[a.code] case final p?)
          '【${a.label}】成長 ${a.growth} → ${a.growth + p}',
    ].join('\n');
    final ok = await confirmAction(
      context,
      title: '成長点を割り振る',
      body: '$summary\n\n合計 $_adding 点を割り振ります。割り振った成長点は振り戻せません。',
      action: '割り振る',
    );
    if (!ok || !mounted) return;
    setState(() => _sending = true);
    CharacterRunResult result;
    try {
      result = await widget.session.character.allocateGrowth(
        appUserId: widget.session.userId,
        points: points,
      );
    } on ApiException catch (e) {
      result = CharacterRunResult(ok: false, message: e.message);
    } catch (e) {
      debugPrint('growth allocate error: $e');
      result = const CharacterRunResult(ok: false, message: '送信できませんでした。');
    }
    if (!mounted) return;
    final navigator = Navigator.of(context);
    final resultContext = navigator.context;
    navigator.pop();
    await showRunResult(
      resultContext,
      title: '成長点の割り振り',
      ok: result.ok,
      message: result.message,
      record: result.record,
    );
    await widget.actions.reload?.call();
  }

  @override
  Widget build(BuildContext context) {
    final g = _growth;
    return SheetShell(
      title: '成長点の割り振り',
      child: _error != null
          ? Text(
              _error!,
              style: TextStyle(color: AppColors.danger, fontSize: 12.5),
            )
          : g == null
          ? Center(child: CircularProgressIndicator(color: AppColors.raspberry))
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '能力値の基礎・ライフパス・クラス・称号・種族倍率は自動で求める値なので変えられません。'
                  '成長だけを、レベルアップで得た成長点で増やせます。\n'
                  '1つの能力値には、レベルアップ1回につき ${g.perLevelUpLimit} 点まで（今は ${g.perAbilityLimit} まで）。'
                  '割り振った点は振り戻せません。',
                  style: sheetHint,
                ),
                const SizedBox(height: 10),
                _summary(g),
                const SizedBox(height: 10),
                for (final a in g.abilities) _row(g, a),
                const SizedBox(height: 12),
                BattlePillButton(
                  label: _adding == 0 ? '割り振る' : '$_adding 点を割り振る',
                  style: 'primary',
                  onTap: _adding == 0 || _sending || widget.actions.busy
                      ? null
                      : () => _allocate(g),
                ),
              ],
            ),
    );
  }

  Widget _summary(CharacterGrowth g) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: AppColors.raspberry.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      'レベル ${g.level}　残りの成長点 ${g.remaining - _adding}'
      '（獲得 ${g.earned}・割り振り済み ${g.spent}）',
      style: TextStyle(
        color: AppColors.ink,
        fontSize: 13,
        fontWeight: FontWeight.bold,
      ),
    ),
  );

  Widget _row(CharacterGrowth g, GrowthAbility a) {
    final adding = _add[a.code] ?? 0;
    final focused = a.label == widget.focus;
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: focused
          ? BoxDecoration(
              color: AppColors.raspberry.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(10),
            )
          : null,
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Text(
              a.label,
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Expanded(
            child: Text(
              adding == 0
                  ? '成長 ${a.growth}'
                  : '成長 ${a.growth} → ${a.growth + adding}',
              style: TextStyle(
                color: adding == 0 ? AppColors.inkSoft : AppColors.raspberry,
                fontSize: 13,
                fontWeight: adding == 0 ? FontWeight.normal : FontWeight.bold,
              ),
            ),
          ),
          IconButton(
            tooltip: '${a.label}の割り振りを1減らす',
            visualDensity: VisualDensity.compact,
            onPressed: adding > 0 && !_sending
                ? () => _change(a.code, -1)
                : null,
            icon: Icon(
              Icons.remove_circle_outline_rounded,
              color: AppColors.raspberry,
            ),
          ),
          SizedBox(
            width: 28,
            child: Text(
              '+$adding',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.ink, fontSize: 13),
            ),
          ),
          IconButton(
            tooltip: '${a.label}に1割り振る',
            visualDensity: VisualDensity.compact,
            onPressed: _room(g, a) > 0 && !_sending
                ? () => _change(a.code, 1)
                : null,
            icon: Icon(
              Icons.add_circle_outline_rounded,
              color: AppColors.raspberry,
            ),
          ),
        ],
      ),
    );
  }
}
