import 'dart:async';

import 'package:flutter/material.dart';

import '../models/battle_status.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/battle/battle_controls.dart';
import '../widgets/battle/battle_declaration_sheet.dart';
import '../widgets/battle/battle_events.dart';
import '../widgets/battle/battle_field.dart';
import '../widgets/battle/battle_floats.dart';
import '../widgets/battle/battle_log_sheet.dart';
import '../widgets/battle/battle_result_card.dart';
import '../widgets/battle/battle_start_card.dart';
import '../widgets/garden_page.dart';
import '../widgets/page_header.dart';
import '../widgets/pill_input_bar.dart';

/// バトル画面。戦闘の開始から進行まで、ボタンと名前の選択で操作する（チャットに書かない）。
/// 戦場に味方とエネミーを並べ、スキルの発動と成否・接近はキャラクターの上に、遭遇・進行・ドロップは戦場の上に出す。
/// チャットの記録は補助の機能で、「ログ」を押したときだけ開く。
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
  /// 数字の演出（battle_unit.dart の _FloatText、1.8 秒）が終わるまで残す。
  static const _floatDuration = Duration(milliseconds: 2000);

  /// キャラクターの上の出来事と、戦場の上の知らせが消えるまで。
  static const _calloutDuration = Duration(milliseconds: 1800);
  static const _noteDuration = Duration(milliseconds: 2800);

  /// 操作を送った直後と、少し後にもう一度読む（Bot の返事が遅れるため）。
  static const _afterSendDelay = Duration(milliseconds: 600);
  static const _settleDelay = Duration(milliseconds: 1500);

  final _textCtrl = TextEditingController();
  final _focusNode = FocusNode();
  final _floatTracker = BattleFloatTracker();
  final _eventTracker = BattleEventTracker();

  Timer? _timer;
  bool _refreshing = false;
  BattleStatus _status = BattleStatus.none;
  String? _error;
  final List<BattleFloat> _floats = [];
  final List<BattleCallout> _callouts = [];
  final List<BattleCallout> _notes = [];

  /// 開いている宣言の窓（閉じるときに使う）と、答えたばかりの宣言の案内（答えた後はもう一度開かない）。
  BuildContext? _sheetContext;
  String? _answeredDeclaration;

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

  /// 戦況を読む。HP が変わった人には数字を出し、新しい出来事を画面に出して、少しして消す。
  Future<void> _refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final status = await widget.session.battle.status(
        me: widget.session.userId,
      );
      // 戦闘の処理中は、前の画面のまま次の読み直しを待つ（空の画面に戻さない）。
      if (status.busy || !mounted) return;

      final floats = _floatTracker.update(status);
      final fresh = _eventTracker.update(status);
      setState(() {
        _status = status;
        _error = null;
        _floats.addAll(floats);
        for (final c in fresh) {
          (c.actorId.isEmpty ? _notes : _callouts).add(c);
        }
      });
      _syncDeclaration(status.inCombat ? status.prompt : null);
      for (final f in floats) {
        Timer(_floatDuration, () {
          if (mounted) setState(() => _floats.removeWhere((x) => x.id == f.id));
        });
      }
      for (final c in fresh) {
        final onActor = c.actorId.isNotEmpty;
        Timer(onActor ? _calloutDuration : _noteDuration, () {
          if (!mounted) return;
          setState(
            () =>
                (onActor ? _callouts : _notes).removeWhere((x) => x.id == c.id),
          );
        });
      }
    } catch (e) {
      debugPrint('battle refresh error: $e');
      if (mounted) setState(() => _error = '通信できませんでした');
    } finally {
      _refreshing = false;
    }
  }

  /// 宣言の確認が来たら、スキルの詳細と宣言・取消を出す窓を開く。
  /// 窓の外では閉じず、答えるまで開いたままにする。案内が変わったら窓を閉じる。
  void _syncDeclaration(BattlePrompt? prompt) {
    final isDeclaration =
        prompt != null && prompt.isDeclaration && prompt.buttons.isNotEmpty;
    if (!isDeclaration) _answeredDeclaration = null;

    if (prompt != null &&
        isDeclaration &&
        prompt.text != _answeredDeclaration) {
      if (_sheetContext != null) return;
      showModalBottomSheet<void>(
        context: context,
        isDismissible: false,
        enableDrag: false,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) {
          _sheetContext = sheetContext;
          return BattleDeclarationSheet(
            prompt: prompt,
            onAnswer: (command) {
              _answeredDeclaration = prompt.text;
              _closeDeclaration();
              _run(command);
            },
          );
        },
      ).whenComplete(() => _sheetContext = null);
    } else {
      _closeDeclaration();
    }
  }

  /// 開いている宣言の窓を閉じる。
  void _closeDeclaration() {
    final sheet = _sheetContext;
    _sheetContext = null;
    if (sheet != null && sheet.mounted) Navigator.of(sheet).pop();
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

  /// 「ログ」：Bot の記録（チャット）を開く。補助の機能なので、押したときだけ読む。
  Future<void> _openLog() async {
    try {
      final messages = await widget.session.chat.fetchMessages();
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => BattleLogSheet(
          messages: messages,
          chat: widget.session.chat,
          appUserId: widget.session.userId,
        ),
      );
    } catch (e) {
      debugPrint('battle log error: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('ログを読めませんでした')));
      }
    }
  }

  /// 下の操作の窓（戦闘の中）。案内の文章・選択肢・ボタン、受付や戦闘の操作、入力欄。
  List<Widget> _footerChildren(BattlePrompt? prompt) {
    final promptCommands = {
      for (final b in prompt?.buttons ?? const <BattlePromptButton>[])
        b.command,
    };

    // 戦闘の受付の操作。エリアが決まって案内が無いときだけ出す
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
    ].where((b) => !promptCommands.contains(b.command)).toList();

    final promptText = prompt?.text ?? '';
    return [
      if (promptText.isNotEmpty) ...[
        const SizedBox(height: 8),
        BattleMessageWindow(title: '今やること', text: promptText),
      ],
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
      // 宣言と行動終了は、案内が無く、自分のキャラクターが今行動できるときだけ出す。
      if (_status.started && prompt == null && _canDeclare) ...[
        const SizedBox(height: 8),
        BattleActionBar(onSend: _run),
      ],
      const SizedBox(height: 2),
      _utilityRow(close: !_status.resultPhase),
      // 入力欄は、番号を入力してもらう案内のときだけ出す。
      if (prompt?.typed == true) ...[
        const SizedBox(height: 4),
        PillInputBar(
          controller: _textCtrl,
          focusNode: _focusNode,
          hintText: '番号を入力（複数は空白で区切る）',
          buttonIcon: Icons.north_east_rounded,
          textInputAction: TextInputAction.send,
          onSubmit: _sendText,
        ),
      ],
    ];
  }

  /// 案内のボタンに「閉じる」（?battle close）があるか。あれば結果の窓には閉じるを重ねて出さない。
  bool _promptHasClose(BattlePrompt? prompt) =>
      prompt != null && prompt.buttons.any((b) => b.command == '?battle close');

  /// 自分のキャラクターが今行動できるか（宣言・行動終了を出すか）。結果の段階では出さない。
  bool get _canDeclare =>
      !_status.resultPhase &&
      _status.actors.any((a) => a.mine && _status.actionable.contains(a.name));

  /// 下のすみの小さな操作：「ログ」（補助）と「戦闘を閉じる」（緊急用・目立たない文字）。
  Widget _utilityRow({required bool close}) {
    return Row(
      children: [
        BattleLogButton(onTap: _openLog),
        const Spacer(),
        if (close) BattleEmergencyClose(onTap: () => _run('?battle close')),
      ],
    );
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
      );
    } else if (!_status.started) {
      body = BattleWaitingCard(status: _status);
    } else if (_status.resultPhase) {
      // 戦闘が終わったら、戦場の代わりに結果を出す。
      body = Center(
        child: SingleChildScrollView(
          child: BattleResultCard(
            result: _status.result,
            // 閉じるは下の案内（探索を終了など）で出す。案内に閉じるが無いときだけ、ここに出す。
            onClose: _promptHasClose(_status.prompt)
                ? null
                : () => _run('?battle close'),
          ),
        ),
      );
    } else {
      body = BattleField(
        status: _status,
        floats: _floats,
        callouts: _callouts,
        notes: _notes,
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
      // 戦闘の外では、ログと（探索が終わっていれば）閉じるだけを出す。
      footer: [
        _BattleFooter(
          children: inCombat
              // 宣言の確認は窓で出すので、下の案内には出さない。
              ? _footerChildren(
                  _status.prompt?.isDeclaration == true ? null : _status.prompt,
                )
              : [_utilityRow(close: _status.finished)],
        ),
      ],
    );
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
