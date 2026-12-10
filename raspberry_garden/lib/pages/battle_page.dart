import 'dart:async';
import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../models/battle_status.dart';
import '../models/discord_message.dart';
import '../routes/application_api.dart';
import '../routes/white_fade.dart';
import '../services/app_user_service.dart';
import '../theme/app_theme.dart';
import '../widgets/page_header.dart';
import '../widgets/pill_input_bar.dart';

/// バトル画面。戦況を見ながら、チャットと同じ戦闘コマンドを送る。
class BattlePage extends StatefulWidget {
  const BattlePage({super.key, this.onOpenMenu});

  final VoidCallback? onOpenMenu;

  @override
  State<BattlePage> createState() => _BattlePageState();
}

class _BattlePageState extends State<BattlePage> with SingleTickerProviderStateMixin {
  static const _interval = Duration(seconds: 2);

  late final AnimationController _fade;
  final _numberCtrl = TextEditingController();
  final _focusNode = FocusNode();

  Timer? _timer;
  bool _refreshing = false;
  String? _appUserId;
  BattleStatus _status = BattleStatus.none;
  List<DiscordMessage> _notices = [];
  String? _error;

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
    _numberCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  /// 戦況と、Bot からの最新の案内（スキル一覧・対象の選択など）を読む。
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
      setState(() {
        _status = status;
        _notices = messages.where((m) => m.appUserId == null).toList().reversed.take(3).toList().reversed.toList();
        _error = null;
      });
    } catch (e) {
      debugPrint('battle refresh error: $e');
      if (mounted) setState(() => _error = '通信できませんでした');
    } finally {
      _refreshing = false;
    }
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

  Future<void> _sendNumber() async {
    final text = _numberCtrl.text.trim();
    if (text.isEmpty) return;
    _numberCtrl.clear();
    await _send('?s $text');
    if (mounted) _focusNode.requestFocus();
  }

  Widget _buildNoCombat() {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
        decoration: glassCard(opacity: 0.9),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('⚔', style: TextStyle(fontSize: 30)),
            SizedBox(height: 6),
            Text(
              '戦闘は始まっていません。\nチャットで「?enc エリア名」と入力すると\n戦闘が始まります。',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.inkSoft, fontSize: 13, height: 1.7),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBattle() {
    final s = _status;
    final allies = s.actors.where((a) => a.team == '味方').toList();
    final enemies = s.actors.where((a) => a.team != '味方').toList();
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _TurnBar(status: s),
        if (_notices.isNotEmpty) ...[
          const SizedBox(height: 8),
          _NoticeBox(messages: _notices),
        ],
        const SizedBox(height: 8),
        if (!s.started)
          _Notice(text: '参加者を集めています。チャットで「?add party」と入力してください。')
        else ...[
          if (enemies.isNotEmpty) const _SectionLabel('エネミー'),
          for (final a in enemies) _ActorCard(actor: a, actionable: s.actionable.contains(a.name)),
          if (allies.isNotEmpty) const _SectionLabel('味方'),
          for (final a in allies) _ActorCard(actor: a, actionable: s.actionable.contains(a.name)),
        ],
      ],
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
                    const SizedBox(height: 10),
                    Expanded(
                      child: _error != null
                          ? Center(child: Text(_error!, style: const TextStyle(color: AppColors.ink)))
                          : !inCombat
                              ? _buildNoCombat()
                              : _buildBattle(),
                    ),
                    if (inCombat) ...[
                      const SizedBox(height: 8),
                      _ActionBar(onSend: _send),
                      const SizedBox(height: 8),
                      Material(
                        color: Colors.transparent,
                        child: PillInputBar(
                          controller: _numberCtrl,
                          focusNode: _focusNode,
                          hintText: 'スキル・対象の番号（例：1）',
                          buttonIcon: Icons.north_east_rounded,
                          textInputAction: TextInputAction.send,
                          onSubmit: _sendNumber,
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

class _TurnBar extends StatelessWidget {
  const _TurnBar({required this.status});

  final BattleStatus status;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: glassCard(radius: 18),
      child: Row(
        children: [
          const Text('ターン ', style: TextStyle(color: AppColors.inkSoft, fontSize: 13)),
          Text('${status.turn}',
              style: const TextStyle(color: AppColors.raspberry, fontSize: 18, fontWeight: FontWeight.bold)),
          const Spacer(),
          if (status.resultPhase)
            const _Chip(label: '結果', strong: true)
          else if (status.activeTeam.isNotEmpty)
            _Chip(label: '${status.activeTeam}の番', strong: true),
        ],
      ),
    );
  }
}

class _ActorCard extends StatelessWidget {
  const _ActorCard({required this.actor, required this.actionable});

  final BattleActor actor;
  final bool actionable;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: glassCard(radius: 18).copyWith(
        border: Border.all(
          color: actor.mine ? AppColors.raspberry : Colors.white,
          width: actor.mine ? 2 : 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (actor.mine) const Padding(
                padding: EdgeInsets.only(right: 4),
                child: Text('♡', style: TextStyle(color: AppColors.raspberry)),
              ),
              Expanded(
                child: Text(
                  actor.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.ink, fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
              _Chip(label: actor.state, strong: actionable),
            ],
          ),
          const SizedBox(height: 6),
          for (final r in actor.resources) _ResourceBar(resource: r),
          if (actor.buffs.isNotEmpty) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [for (final b in actor.buffs) _Chip(label: b)],
            ),
          ],
        ],
      ),
    );
  }
}

class _ResourceBar extends StatelessWidget {
  const _ResourceBar({required this.resource});

  final BattleResource resource;

  @override
  Widget build(BuildContext context) {
    final ratio = resource.max <= 0 ? 0.0 : (resource.value / resource.max).clamp(0.0, 1.0).toDouble();
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox(
            width: 42,
            child: Text(resource.name, style: const TextStyle(color: AppColors.inkSoft, fontSize: 12)),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 9,
                backgroundColor: AppColors.blush,
                valueColor: const AlwaysStoppedAnimation(AppColors.raspberry),
              ),
            ),
          ),
          SizedBox(
            width: 70,
            child: Text(
              '${_num(resource.value)}/${_num(resource.max)}',
              textAlign: TextAlign.right,
              style: const TextStyle(color: AppColors.ink, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  static String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
      child: Text(text, style: const TextStyle(color: AppColors.raspberry, fontSize: 13, fontWeight: FontWeight.bold)),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, this.strong = false});

  final String label;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: strong ? AppColors.raspberry : AppColors.blush.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: strong ? Colors.white : AppColors.ink,
          fontSize: 11.5,
          fontWeight: strong ? FontWeight.bold : FontWeight.normal,
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: glassCard(radius: 18),
      child: Text(text, style: const TextStyle(color: AppColors.ink, fontSize: 13.5, height: 1.6)),
    );
  }
}

/// Bot からの最新の案内（スキル一覧・選択の質問など）。
class _NoticeBox extends StatelessWidget {
  const _NoticeBox({required this.messages});

  final List<DiscordMessage> messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: glassCard(radius: 18, opacity: 0.94),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('案内', style: TextStyle(color: AppColors.raspberry, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          for (final m in messages)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(m.content, style: const TextStyle(color: AppColors.ink, fontSize: 13, height: 1.6)),
            ),
        ],
      ),
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.onSend});

  final Future<void> Function(String command) onSend;

  @override
  Widget build(BuildContext context) {
    const actions = [
      ('宣言', '?dec'),
      ('決定', '?y'),
      ('取消', '?n'),
      ('行動終了', '?end'),
      ('状況', '?battle status'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (label, command) in actions)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Material(
                color: Colors.white,
                shape: const StadiumBorder(side: BorderSide(color: AppColors.blush, width: 1.5)),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => onSend(command),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Text(label,
                        style: const TextStyle(color: AppColors.raspberry, fontSize: 13, fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
