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
import '../widgets/battle/battle_start_card.dart';
import '../widgets/garden_page.dart';
import '../widgets/page_header.dart';
import '../widgets/pill_input_bar.dart';

/// バトル画面。戦闘の開始から進行まで、ボタンと名前の選択で操作する（チャットに書かない）。
/// 戦場に味方とエネミーを並べ、HP の増減を数字で出す。チャットの記録は「ログ」で確認する。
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

  /// 操作を送った直後と、少し後にもう一度読む（Bot の返事が遅れるため）。
  static const _afterSendDelay = Duration(milliseconds: 600);
  static const _settleDelay = Duration(milliseconds: 1500);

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
      final status = await widget.session.battle.status(
        me: widget.session.userId,
      );
      // 戦闘の処理中は、前の画面のまま次の読み直しを待つ（空の画面に戻さない）。
      if (status.busy) return;
      // 戦闘の外でも、Bot の最新の案内（失敗の理由など）を戦闘前の画面に出すため読む。
      final messages = await widget.session.chat.fetchMessages();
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

  /// バトルの操作を送る。操作の発言はチャットに出さず、Bot の返事を読み直して画面を更新する。
  Future<void> _send(String command) async {
    try {
      await widget.session.battle.command(
        command: command,
        appUserId: widget.session.userId,
      );
    } catch (e) {
      debugPrint('battle send error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('送信に失敗しました: $e')));
      return;
    }
    await Future<void>.delayed(_afterSendDelay);
    await _refresh();
    await Future<void>.delayed(_settleDelay);
    await _refresh();
  }

  /// ボタンや選択肢から操作を送る。戦闘を閉じるときは、押し間違いを防ぐために確かめる。
  Future<void> _run(String command) async {
    if (command == '?battle close' && !await _confirmClose()) return;
    await _send(command);
  }

  Future<bool> _confirmClose() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('戦闘を閉じますか？'),
        content: const Text('今の戦闘（探索）を終わりにします。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('やめる'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('閉じる'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  /// 入力欄の名前・数量を送る（案内が名前や数量を求めたときだけ使う）。
  Future<void> _sendText() async {
    final text = _textCtrl.text.trim();
    if (text.isEmpty) return;
    _textCtrl.clear();
    await _run('?s $text');
    if (mounted) _focusNode.requestFocus();
  }

  /// エリア名で探索を始める（?enc エリア名）。
  void _startArea(String area) {
    _run('?enc $area');
  }

  void _openLog() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BattleLogSheet(messages: _messages),
    );
  }

  /// 操作の窓。案内が出しているボタンと同じものは、重ねて出さない。
  List<Widget> _footerChildren(BattlePrompt? prompt) {
    final promptCommands = {
      for (final b in prompt?.buttons ?? const <BattlePromptButton>[])
        b.command,
    };

    // 戦闘の受付・終了の操作。エリアが決まって案内が無いときだけ、受付の操作を出す
    // （探索の途中で参加・戦闘開始を押すと、Bot は「エネミーがいない」と返すだけになるため）。
    final session = [
      if (!_status.started && prompt == null && _status.area.isNotEmpty) ...[
        const BattlePromptButton(
          label: '参加',
          command: '?add party',
          style: 'primary',
        ),
        if (_status.isHost)
          const BattlePromptButton(
            label: '戦闘開始',
            command: '?battle start',
            style: 'success',
          ),
      ],
      const BattlePromptButton(
        label: '戦闘を閉じる',
        command: '?battle close',
        style: 'danger',
      ),
    ].where((b) => !promptCommands.contains(b.command)).toList();

    final promptText = prompt?.text ?? '';
    return [
      const SizedBox(height: 8),
      BattleMessageWindow(
        title: prompt != null ? '今やること' : '案内',
        text: promptText.isNotEmpty
            ? promptText
            : (_latestNotice?.content ?? '（まだ案内はありません）'),
        onLog: _openLog,
      ),
      if (prompt != null && prompt.choices.isNotEmpty) ...[
        const SizedBox(height: 8),
        BattleChoicePanel(
          // 選択肢が変わったら、選びかけの状態を捨てる。
          key: ValueKey(
            '${prompt.text}|${prompt.choices.map((c) => c.value).join(',')}',
          ),
          choices: prompt.choices,
          maxSelections: prompt.maxSelections,
          onSend: _run,
        ),
      ],
      if (prompt != null && prompt.buttons.isNotEmpty) ...[
        const SizedBox(height: 8),
        BattleButtonRow(buttons: prompt.buttons, onSend: _run),
      ],
      if (session.isNotEmpty) ...[
        const SizedBox(height: 8),
        BattleButtonRow(buttons: session, onSend: _run),
      ],
      if (_status.started) ...[
        const SizedBox(height: 8),
        BattleActionBar(onSend: _run, skip: promptCommands),
      ],
      const SizedBox(height: 6),
      PillInputBar(
        controller: _textCtrl,
        focusNode: _focusNode,
        hintText: '名前や数量を入力して送る（必要なときだけ）',
        buttonIcon: Icons.north_east_rounded,
        textInputAction: TextInputAction.send,
        onSubmit: _sendText,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final inCombat = _status.inCombat;

    final Widget body;
    if (_error != null) {
      body = Center(
        child: Text(_error!, style: const TextStyle(color: AppColors.ink)),
      );
    } else if (!inCombat) {
      body = BattleStartCard(
        onStart: _startArea,
        lastRun: _status.finished ? _status.lastRun : null,
        notice: _latestNotice?.content,
      );
    } else if (!_status.started) {
      body = BattleWaitingCard(status: _status);
    } else {
      body = BattleField(status: _status, floats: _floats);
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
          ? [_BattleFooter(children: _footerChildren(_status.prompt))]
          : _finishedFooter(),
    );
  }

  /// 探索が遭遇なしで終わったあとの操作。閉じると、戦闘前の画面（エリアの入力）に戻る。
  List<Widget> _finishedFooter() {
    if (!_status.finished) return const [];
    return [
      _BattleFooter(
        children: [
          BattleButtonRow(
            buttons: const [
              BattlePromptButton(
                label: '戦闘を閉じる',
                command: '?battle close',
                style: 'danger',
              ),
            ],
            onSend: _run,
          ),
        ],
      ),
    ];
  }
}

/// 操作の窓。高さが足りないときは中でスクロールし、戦場の絵を押しのけすぎないようにする。
class _BattleFooter extends StatelessWidget {
  const _BattleFooter({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.5;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}
