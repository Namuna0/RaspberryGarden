import 'dart:async';
import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../models/battle_status.dart';
import '../models/discord_message.dart';
import '../routes/application_api.dart';
import '../routes/white_fade.dart';
import '../services/app_user_service.dart';
import '../theme/app_theme.dart';
import '../widgets/battle_unit.dart';
import '../widgets/page_header.dart';
import '../widgets/pill_input_bar.dart';

/// バトル画面。戦場に味方とエネミーを並べ、HP の増減を数字で出す。
/// 操作はチャットと同じコマンドを送る。チャットの記録は「ログ」で確認する。
class BattlePage extends StatefulWidget {
  const BattlePage({super.key, this.onOpenMenu});

  final VoidCallback? onOpenMenu;

  @override
  State<BattlePage> createState() => _BattlePageState();
}

class _BattlePageState extends State<BattlePage> with SingleTickerProviderStateMixin {
  static const _interval = Duration(seconds: 2);
  static const _floatDuration = Duration(milliseconds: 1300);

  late final AnimationController _fade;
  final _textCtrl = TextEditingController();
  final _focusNode = FocusNode();

  Timer? _timer;
  bool _refreshing = false;
  String? _appUserId;
  BattleStatus _status = BattleStatus.none;
  List<DiscordMessage> _messages = [];
  String? _error;

  // HP の増減を数字で出すための、前回の HP と表示中の数字。
  final Map<String, double> _lastHp = {};
  final List<BattleFloat> _floats = [];
  int _floatSeq = 0;

  @override
  void initState() {
    super.initState();
    _fade = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
      value: 1.0,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await _fade.reverse().timeout(const Duration(milliseconds: 500), onTimeout: () {});
      _appUserId = await AppUserService.getOrCreateAppUserId();
      await _refresh();
      _timer = Timer.periodic(_interval, (_) => _refresh());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _fade.dispose();
    _textCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  /// 戦況とチャットを読む。HP が変わった人には数字を出す。
  Future<void> _refresh() async {
    final me = _appUserId;
    if (me == null || _refreshing) return;
    _refreshing = true;
    try {
      final status = await fetchBattleStatus(
        baseUrl: AppConfig.baseUrl,
        apiKey: AppConfig.apiKey,
        appUserId: me,
      );
      final messages = status.inCombat
          ? await fetchDiscordMessages(baseUrl: AppConfig.baseUrl, apiKey: AppConfig.apiKey)
          : <DiscordMessage>[];
      if (!mounted) return;
      final floats = _damageFloats(status);
      setState(() {
        _status = status;
        _messages = messages;
        _error = null;
        _floats.addAll(floats);
      });
      for (final f in floats) {
        Timer(_floatDuration, () {
          if (mounted) setState(() => _floats.removeWhere((x) => x.id == f.id));
        });
      }
    } catch (e) {
      debugPrint('battle refresh error: $e');
      if (mounted) setState(() => _error = '通信できませんでした');
    } finally {
      _refreshing = false;
    }
  }

  static double? _hpOf(BattleActor a) {
    for (final r in a.resources) {
      if (r.name == 'HP') return r.value;
    }
    return null;
  }

  static String _fmt(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  /// 前回から HP が変わった人の数字を作る。戦闘が無いときは記録を消す。
  List<BattleFloat> _damageFloats(BattleStatus status) {
    if (!status.inCombat || !status.started) {
      _lastHp.clear();
      return [];
    }
    final out = <BattleFloat>[];
    final next = <String, double>{};
    for (final a in status.actors) {
      final hp = _hpOf(a);
      if (hp == null) continue;
      next[a.id] = hp;
      final prev = _lastHp[a.id];
      if (prev != null && prev != hp) {
        final diff = hp - prev;
        out.add(BattleFloat(
          id: ++_floatSeq,
          actorId: a.id,
          text: diff < 0 ? '-${_fmt(-diff)}' : '+${_fmt(diff)}',
          heal: diff > 0,
        ));
      }
    }
    _lastHp
      ..clear()
      ..addAll(next);
    return out;
  }

  /// 最新の案内（Bot の返事。アプリから送った発言は除く）。
  DiscordMessage? get _latestNotice {
    for (var i = _messages.length - 1; i >= 0; i--) {
      if (_messages[i].appUserId == null) return _messages[i];
    }
    return null;
  }

  /// チャットと同じコマンドを、このユーザーの操作として送る。
  Future<void> _send(String command) async {
    final me = _appUserId;
    if (me == null) return;
    try {
      await sendDiscordMessage(
        baseUrl: AppConfig.baseUrl,
        apiKey: AppConfig.apiKey,
        message: command,
        appUserId: me,
      );
      await Future<void>.delayed(const Duration(milliseconds: 600));
      await _refresh();
    } catch (e) {
      debugPrint('battle send error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('送信に失敗しました: $e')));
    }
  }

  Future<void> _sendText() async {
    final text = _textCtrl.text.trim();
    if (text.isEmpty) return;
    _textCtrl.clear();
    await _send('?s $text');
    if (mounted) _focusNode.requestFocus();
  }

  void _openLog() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _LogSheet(messages: _messages),
    );
  }

  Widget _buildField() {
    final s = _status;
    if (!s.started) {
      return Center(
        child: _InfoCard(text: '参加者を集めています。\nチャットで「?add party」と入力してください。'),
      );
    }
    final enemies = s.actors.where((a) => a.team != '味方').toList();
    final allies = s.actors.where((a) => a.team == '味方').toList();

    Widget row(List<BattleActor> list) => Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 12,
          children: [
            for (final a in list)
              BattleUnit(
                actor: a,
                active: s.actionable.contains(a.name),
                floats: _floats.where((f) => f.actorId == a.id).toList(),
              ),
          ],
        );

    // 戦場：上がエネミー、下が味方。行動できるキャラクターは金色に光る。
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
      decoration: glassCard(radius: 24, opacity: 0.45),
      child: Stack(
        children: [
          Column(
            children: [
              const SizedBox(height: 34),
              Expanded(child: Center(child: SingleChildScrollView(child: row(enemies)))),
              Container(
                height: 1,
                margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
                color: Colors.white.withValues(alpha: 0.9),
              ),
              Expanded(child: Center(child: SingleChildScrollView(child: row(allies)))),
            ],
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Center(child: _TurnChip(status: s)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inCombat = _status.inCombat;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/main.png', fit: BoxFit.cover),
          Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PageHeader(title: 'バトル', icon: Icons.shield_rounded, onMenu: widget.onOpenMenu),
                    const SizedBox(height: 8),
                    Expanded(
                      child: _error != null
                          ? Center(child: Text(_error!, style: const TextStyle(color: AppColors.ink)))
                          : inCombat
                              ? _buildField()
                              : Center(
                                  child: _InfoCard(
                                    text: '⚔ 戦闘は始まっていません。\nチャットで「?enc エリア名」と入力すると\n戦闘が始まります。',
                                  ),
                                ),
                    ),
                    if (inCombat) ...[
                      const SizedBox(height: 8),
                      _MessageWindow(notice: _latestNotice, onLog: _openLog),
                      const SizedBox(height: 8),
                      _CommandWindow(onSend: _send),
                      const SizedBox(height: 6),
                      _NumberPad(onSend: _send),
                      const SizedBox(height: 6),
                      Material(
                        color: Colors.transparent,
                        child: PillInputBar(
                          controller: _textCtrl,
                          focusNode: _focusNode,
                          hintText: '名前・番号で選ぶ（例：1）',
                          buttonIcon: Icons.north_east_rounded,
                          textInputAction: TextInputAction.send,
                          onSubmit: _sendText,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          WhiteFadeOverlay(animation: _fade, curve: Curves.easeOut),
        ],
      ),
    );
  }
}

class _TurnChip extends StatelessWidget {
  const _TurnChip({required this.status});

  final BattleStatus status;

  @override
  Widget build(BuildContext context) {
    final side = status.resultPhase
        ? '結果'
        : status.activeTeam.isEmpty
            ? ''
            : '${status.activeTeam}の番';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.blush, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'ターン ${status.turn}',
            style: const TextStyle(color: AppColors.ink, fontSize: 12, fontWeight: FontWeight.bold),
          ),
          if (side.isNotEmpty) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.raspberry,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                side,
                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
      decoration: glassCard(opacity: 0.9),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(color: AppColors.inkSoft, fontSize: 13, height: 1.7),
      ),
    );
  }
}

/// 最新の案内（Bot の返事など）を1枚のメッセージ窓に出す。長い時はスクロールする。
class _MessageWindow extends StatelessWidget {
  const _MessageWindow({required this.notice, required this.onLog});

  final DiscordMessage? notice;
  final VoidCallback onLog;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
      decoration: glassCard(radius: 16, opacity: 0.94),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  notice?.user ?? '案内',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.raspberry, fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
              TextButton.icon(
                onPressed: onLog,
                icon: const Icon(Icons.receipt_long_rounded, size: 16),
                label: const Text('ログ'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.raspberry,
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 72),
            child: SingleChildScrollView(
              child: Text(
                notice?.content ?? '（まだ案内はありません）',
                style: const TextStyle(color: AppColors.ink, fontSize: 13, height: 1.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 行動のコマンド（宣言・決定・取消・行動終了・状況）。
class _CommandWindow extends StatelessWidget {
  const _CommandWindow({required this.onSend});

  final Future<void> Function(String command) onSend;

  static const _commands = [
    ('宣言', '?dec'),
    ('決定', '?y'),
    ('取消', '?n'),
    ('行動終了', '?end'),
    ('状況', '?battle status'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: glassCard(radius: 16, opacity: 0.94),
      child: Row(
        children: [
          for (final (label, command) in _commands)
            Expanded(
              child: _CommandButton(
                label: label,
                primary: command == '?y',
                onTap: () => onSend(command),
              ),
            ),
        ],
      ),
    );
  }
}

class _CommandButton extends StatelessWidget {
  const _CommandButton({required this.label, required this.primary, required this.onTap});

  final String label;
  final bool primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: Colors.transparent,
        child: Ink(
          height: 38,
          decoration: BoxDecoration(
            gradient: primary ? AppColors.gradient : null,
            color: primary ? null : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: primary ? null : Border.all(color: AppColors.blush, width: 1.5),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: TextStyle(
                    color: primary ? Colors.white : AppColors.raspberry,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 対象・スキルの番号を1〜10で選ぶ（?s 番号）。
class _NumberPad extends StatelessWidget {
  const _NumberPad({required this.onSend});

  final Future<void> Function(String command) onSend;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var n = 1; n <= 10; n++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Material(
                color: Colors.transparent,
                child: Ink(
                  height: 30,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.blush, width: 1.5),
                  ),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => onSend('?s $n'),
                    child: Center(
                      child: Text(
                        '$n',
                        style: const TextStyle(
                          color: AppColors.raspberry,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// 戦闘ログ（チャットの記録）。新しいものを上にして確認する。
class _LogSheet extends StatelessWidget {
  const _LogSheet({required this.messages});

  final List<DiscordMessage> messages;

  static String _hhmm(DateTime t) {
    final l = t.toLocal();
    return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height * 0.7;
    final newestFirst = messages.reversed.toList();
    return Container(
      height: height,
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      decoration: glassCard(radius: 24, opacity: 0.97),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.receipt_long_rounded, color: AppColors.raspberry, size: 18),
              const SizedBox(width: 6),
              const Text(
                '戦闘ログ（記録）',
                style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              Text('${messages.length}件', style: const TextStyle(color: AppColors.inkSoft, fontSize: 12)),
            ],
          ),
          const Divider(color: AppColors.blush),
          Expanded(
            child: newestFirst.isEmpty
                ? const Center(
                    child: Text('まだ記録がありません', style: TextStyle(color: AppColors.inkSoft)),
                  )
                : ListView.separated(
                    itemCount: newestFirst.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final m = newestFirst[i];
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${m.user}  ${_hhmm(m.time)}',
                            style: const TextStyle(color: AppColors.inkSoft, fontSize: 11),
                          ),
                          SelectableText(
                            m.content,
                            style: const TextStyle(color: AppColors.ink, fontSize: 13, height: 1.5),
                          ),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
