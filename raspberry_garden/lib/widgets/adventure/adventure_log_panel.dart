import 'dart:async';

import 'package:flutter/material.dart';

import '../../api/adventure_api.dart';
import '../../api/api_client.dart';
import '../../models/discord_message.dart';
import '../../theme/app_theme.dart';
import '../../models/command_catalog.dart';
import '../command_list_sheet.dart';
import '../../utils/app_lifecycle.dart';
import '../../utils/format.dart';
import '../pill_input_bar.dart';

/// 冒険のログ（現在地のエリアのチャンネルの記録）。冒険の画面の「ログの画面」に置く。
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

  /// 記録を読み直す。
  final Future<AdventureLog> Function() load;

  /// 発言を送る（現在地のエリアのチャンネルへ）。
  final Future<void> Function(String message) send;

  @override
  State<AdventureLogPanel> createState() => _AdventureLogPanelState();
}

class _AdventureLogPanelState extends State<AdventureLogPanel> {
  static const _interval = Duration(seconds: 3);

  /// 送ったあと、Bot の返事を待ってから記録を読み直す時間。
  static const _settleDelay = Duration(milliseconds: 800);
  static final _mention = RegExp(r'<@[!&]?\d+>\s*');

  final _textCtrl = TextEditingController();
  final _focusNode = FocusNode();
  AdventureLog? _log;
  String? _loadError;
  Timer? _timer;
  bool _loading = false;
  bool _sending = false;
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
      final log = await widget.load();
      if (mounted) {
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

  /// 入力欄の文章を送る。送れたら入力欄を空にして、少し待って記録を読み直す。
  /// 送れなかったときは入力を残して理由を出す。
  Future<void> _send([String? command]) async {
    final text = (command ?? _textCtrl.text).trim();
    if (text.isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _notice = null;
    });
    String? notice;
    try {
      await widget.send(text);
      if (command == null) _textCtrl.clear();
    } catch (e) {
      debugPrint('adventure log send error: $e');
      notice = failureText('送信できませんでした', e);
    }
    // 待っている間に窓が閉じられていたら、何もしない。
    if (!mounted) return;
    setState(() {
      _sending = false;
      _notice = notice;
    });
    _focusNode.requestFocus();
    if (notice == null) {
      await Future<void>.delayed(_settleDelay);
      if (mounted) await _reload();
    }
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
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        channel.isEmpty ? '' : '#$channel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.inkSoft,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    if (log != null)
                      Text(
                        '${log.messages.length}件',
                        style: const TextStyle(
                          color: AppColors.inkSoft,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
                const Divider(color: AppColors.blush),
                Expanded(
                  child: log == null
                      ? Center(
                          child: _loadError != null
                              ? Text(
                                  _loadError!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AppColors.raspberry,
                                  ),
                                )
                              : const CircularProgressIndicator(
                                  color: AppColors.raspberry,
                                ),
                        )
                      : newestFirst.isEmpty
                      ? const Center(
                          child: Text(
                            'まだ記録がありません',
                            style: TextStyle(color: AppColors.inkSoft),
                          ),
                        )
                      : ListView.separated(
                          itemCount: newestFirst.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (_, i) => _LogEntry(
                            message: newestFirst[i],
                            mention: _mention,
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
        if (_notice != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              _notice!,
              style: const TextStyle(color: AppColors.raspberry, fontSize: 12),
            ),
          ),
        const SizedBox(height: 6),
        Row(
          children: [
            CommandListButton(onTap: _openCommands),
            const SizedBox(width: 8),
            Expanded(
              child: PillInputBar(
                controller: _textCtrl,
                focusNode: _focusNode,
                hintText: channel.isEmpty
                    ? 'エリアのチャンネルに送る（コマンドも可）'
                    : '#$channel に送る（コマンドも可）',
                buttonIcon: Icons.north_east_rounded,
                onSubmit: _send,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _LogEntry extends StatelessWidget {
  const _LogEntry({required this.message, required this.mention});

  final DiscordMessage message;
  final RegExp mention;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '${message.user}  ${formatClock(message.time)}',
        style: const TextStyle(color: AppColors.inkSoft, fontSize: 11),
      ),
      SelectableText(
        message.content.replaceAll(mention, ''),
        style: const TextStyle(color: AppColors.ink, fontSize: 13, height: 1.5),
      ),
    ],
  );
}
