import 'dart:async';

import 'package:flutter/material.dart';

import '../models/battle_status.dart';
import '../models/discord_message.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/battle/battle_controls.dart';
import '../widgets/battle/battle_field.dart';
import '../widgets/battle/battle_floats.dart';
import '../widgets/battle/battle_log_sheet.dart';
import '../widgets/garden_page.dart';
import '../widgets/info_card.dart';
import '../widgets/page_header.dart';
import '../widgets/pill_input_bar.dart';

/// バトル画面。戦場に味方とエネミーを並べ、HP の増減を数字で出す。
/// 操作はチャットと同じコマンドを送る。チャットの記録は「ログ」で確認する。
class BattlePage extends StatefulWidget {
  const BattlePage({super.key, required this.session, this.onOpenMenu});

  final AppSession session;

  /// 見出しのメニューボタンで、横のメニューを開く。
  final VoidCallback? onOpenMenu;

  @override
  State<BattlePage> createState() => _BattlePageState();
}

class _BattlePageState extends State<BattlePage> {
  static const _interval = Duration(seconds: 2);
  static const _floatDuration = Duration(milliseconds: 1300);

  /// 送った直後は、Bot が反映するまで少し待ってから読み直す。
  static const _afterSendDelay = Duration(milliseconds: 600);

  final _textCtrl = TextEditingController();
  final _focusNode = FocusNode();
  final _floatTracker = BattleFloatTracker();

  Timer? _timer;
  bool _refreshing = false;
  BattleStatus _status = BattleStatus.none;
  List<DiscordMessage> _messages = [];
  String? _error;
  final List<BattleFloat> _floats = [];

  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(_interval, (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _textCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  /// 戦況とチャットを読む。HP が変わった人には数字を出す。
  Future<void> _refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final status = await widget.session.battle.status(me: widget.session.userId);
      final messages = status.inCombat
          ? await widget.session.chat.fetchMessages()
          : <DiscordMessage>[];
      if (!mounted) return;

      final floats = _floatTracker.update(status);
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

  /// 最新の案内（Bot の返事。アプリから送った発言は除く）。
  DiscordMessage? get _latestNotice {
    for (final m in _messages.reversed) {
      if (!m.isFromApp) return m;
    }
    return null;
  }

  /// チャットと同じコマンドを、この利用者の操作として送る。
  Future<void> _send(String command) async {
    try {
      await widget.session.chat.send(
        message: command,
        appUserId: widget.session.userId,
      );
      await Future<void>.delayed(_afterSendDelay);
      await _refresh();
    } catch (e) {
      debugPrint('battle send error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('送信に失敗しました: $e')),
      );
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
      builder: (_) => BattleLogSheet(messages: _messages),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inCombat = _status.inCombat;

    final Widget body;
    if (_error != null) {
      body = Center(child: Text(_error!, style: const TextStyle(color: AppColors.ink)));
    } else if (inCombat) {
      body = BattleField(status: _status, floats: _floats);
    } else {
      body = const Center(
        child: InfoCard(
          text: '⚔ 戦闘は始まっていません。\nチャットで「?enc エリア名」と入力すると\n戦闘が始まります。',
        ),
      );
    }

    return GardenPage(
      header: PageHeader(
        title: 'バトル',
        icon: Icons.shield_rounded,
        onMenu: widget.onOpenMenu,
      ),
      headerGap: 8,
      body: body,
      footer: inCombat
          ? [
              const SizedBox(height: 8),
              BattleMessageWindow(notice: _latestNotice, onLog: _openLog),
              const SizedBox(height: 8),
              BattleCommandWindow(onSend: _send),
              const SizedBox(height: 6),
              BattleNumberPad(onSend: _send),
              const SizedBox(height: 6),
              PillInputBar(
                controller: _textCtrl,
                focusNode: _focusNode,
                hintText: '名前・番号で選ぶ（例：1）',
                buttonIcon: Icons.north_east_rounded,
                textInputAction: TextInputAction.send,
                onSubmit: _sendText,
              ),
            ]
          : const [],
    );
  }
}
