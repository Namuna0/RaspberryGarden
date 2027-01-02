import 'dart:async';

import 'package:flutter/material.dart';

import '../../api/adventure_api.dart';
import '../../api/api_client.dart';
import '../../theme/app_theme.dart';
import '../../models/command_catalog.dart';
import '../command_list_sheet.dart';
import '../../utils/app_lifecycle.dart';
import '../chat/chat_message_list.dart';
import '../send_bar.dart';

/// 冒険のログ（現在地のエリアのチャンネルの記録）。冒険の画面の「ログの画面」に置く。農地の画面では、農地のスレッドを出す。
/// 新しいものを上にして確認する。見えている間は、少しごとに読み直す（宣言の結果が届いたら出す）。
/// 下の入力欄から、そのチャンネルに発言できる（コマンドも送れる。一覧からも選べる）。
class AdventureLogPanel extends StatefulWidget {
  const AdventureLogPanel({
    super.key,
    required this.load,
    required this.send,
    this.active = true,
  });

  /// 見えている間だけ true。false の間は読み直さない。
  final bool active;

  /// 記録を読み直す。前に読んだものを渡すので、変わっていなければそれをそのまま返してよい（描き直さない）。
  final Future<AdventureLog> Function(AdventureLog? last) load;

  /// 発言を送る（現在地のエリアのチャンネルへ）。
  final Future<void> Function(String message) send;

  @override
  State<AdventureLogPanel> createState() => _AdventureLogPanelState();
}

class _AdventureLogPanelState extends State<AdventureLogPanel> {
  static const _interval = Duration(seconds: 3);

  /// 送ったあと、Bot の返事を待ってから記録を読み直す時間。
  static const _settleDelay = Duration(milliseconds: 800);

  final _textCtrl = TextEditingController();
  final _focusNode = FocusNode();
  AdventureLog? _log;
  String? _loadError;
  Timer? _timer;
  bool _loading = false;
  String? _notice;

  @override
  void initState() {
    super.initState();
    if (widget.active) _reload();
    _timer = Timer.periodic(_interval, (_) {
      // 見ていない間と、アプリが裏に回っている（隠れている）間は読み直さない
      if (widget.active &&
          appInForeground(WidgetsBinding.instance.lifecycleState)) {
        _reload();
      }
    });
  }

  @override
  void didUpdateWidget(AdventureLogPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _reload();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _textCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    if (_loading) return;
    _loading = true;
    try {
      final log = await widget.load(_log);
      if (mounted && !identical(log, _log)) {
        setState(() {
          _log = log;
          _loadError = null;
        });
      }
    } catch (e) {
      debugPrint('adventure log reload error: $e');
      // まだ一度も読めていないときだけ、読めなかったことを出す
      if (mounted && _log == null) {
        setState(() => _loadError = failureText('ログを読めませんでした', e));
      }
    } finally {
      _loading = false;
    }
  }

  /// 発言やコマンドを送る。送れたら true を返し、少し待って記録を読み直す。
  /// 送れなかったときは理由を出す（打った文章は、欄のほうで戻す）。
  Future<bool> _send(String text) async {
    setState(() => _notice = null);
    try {
      await widget.send(text);
    } catch (e) {
      debugPrint('adventure log send error: $e');
      if (mounted) {
        setState(() => _notice = failureText('送信できませんでした', e));
      }
      return false;
    }
    Timer(_settleDelay, () {
      if (mounted) _reload();
    });
    return true;
  }

  /// 「コマンド」：一覧から選ぶ。そのまま送るものは送り、名前などが要るものは入力欄に頭を入れる。
  void _openCommands() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => CommandListSheet(
        categories: chatCommandCatalog,
        onSend: (command) {
          Navigator.of(sheetContext).pop();
          _send(command);
        },
        onFill: (head) {
          Navigator.of(sheetContext).pop();
          _textCtrl
            ..text = head
            ..selection = TextSelection.collapsed(offset: head.length);
          _focusNode.requestFocus();
        },
        onInsert: (text) {
          Navigator.of(sheetContext).pop();
          _textCtrl
            ..text = _textCtrl.text + text
            ..selection = TextSelection.collapsed(
              offset: _textCtrl.text.length,
            );
          _focusNode.requestFocus();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final log = _log;
    final channel = log?.channel ?? '';
    final newestFirst = log?.messages.reversed.toList() ?? const [];
    // 高さが変わっている間（キーボードが動いている間）に作り直さないよう、先に作っておく
    final heading = [
      Row(
        children: [
          Expanded(
            child: Text(
              channel.isEmpty ? '' : '#$channel',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
            ),
          ),
          if (log != null)
            Text(
              '${log.messages.length}件',
              style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
            ),
        ],
      ),
      Divider(color: AppColors.blush),
    ];
    final records = Expanded(
      child: log == null
          ? Center(
              child: _loadError != null
                  ? Text(
                      _loadError!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.raspberry),
                    )
                  : CircularProgressIndicator(color: AppColors.raspberry),
            )
          : newestFirst.isEmpty
          ? Center(
              child: Text(
                'まだ記録がありません',
                style: TextStyle(color: AppColors.inkSoft),
              ),
            )
          // チャットの画面と同じ吹き出しで出す（自分の発言は右）
          : ListView.builder(
              itemCount: newestFirst.length,
              itemBuilder: (_, i) {
                final m = newestFirst[i];
                return ChatMessageRow(
                  message: m,
                );
              },
            ),
    );
    return Column(
      children: [
        Expanded(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.82),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.blush),
            ),
            child: LayoutBuilder(
              builder: (context, box) => Column(
                children: [
                  // 低い画面では、名前の行を省いて、記録を出す
                  if (box.maxHeight > 60) ...heading,
                  records,
                ],
              ),
            ),
          ),
        ),
        if (_notice != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              _notice!,
              style: TextStyle(color: AppColors.raspberry, fontSize: 12),
            ),
          ),
        const SizedBox(height: 6),
        Row(
          children: [
            CommandListButton(onTap: _openCommands),
            const SizedBox(width: 8),
            Expanded(
              child: SendBar(
                controller: _textCtrl,
                focusNode: _focusNode,
                hintText: channel.isEmpty
                    ? 'エリアのチャンネルに送る（コマンドも可）'
                    : '#$channel に送る（コマンドも可）',
                buttonIcon: Icons.north_east_rounded,
                onSend: _send,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
