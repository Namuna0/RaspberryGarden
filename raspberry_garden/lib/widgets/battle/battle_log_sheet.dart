import 'dart:async';

import 'package:flutter/material.dart';

import '../../api/adventure_api.dart';
import '../../api/api_client.dart';
import '../../theme/app_theme.dart';
import '../../utils/discord_text.dart';
import '../garden_popup.dart';
import '../chat/chat_message_list.dart';
import '../send_bar.dart';

/// 戦闘ログ（戦闘のチャンネルの記録。冒険の戦闘ならエリアのチャンネル）。新しいものを上にして確認する。
/// 下の入力欄から、そのチャンネルに送れる（コマンドも同じ）。送ったあとは記録を読み直す。
class BattleLogSheet extends StatefulWidget {
  const BattleLogSheet({
    super.key,
    required this.log,
    required this.load,
    required this.send,
  });

  /// 開いた時点の記録。
  final AdventureLog log;

  /// 記録を読み直す。
  final Future<AdventureLog> Function() load;

  /// 発言を送る（記録を読んでいるチャンネルへ）。
  final Future<void> Function(String message) send;

  @override
  State<BattleLogSheet> createState() => _BattleLogSheetState();
}

class _BattleLogSheetState extends State<BattleLogSheet> {
  /// 送ったあと、Bot の返事を待ってから記録を読み直す時間。
  static const _settleDelay = Duration(milliseconds: 800);

  final _textCtrl = TextEditingController();
  final _focusNode = FocusNode();
  late AdventureLog _log = widget.log;
  String? _notice;

  @override
  void dispose() {
    _textCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  /// 入力欄の文章を送る。送れたら true を返し、少し待って記録を読み直す。
  /// 送れなかったときは理由を出す（文章は、欄のほうで戻す）。
  Future<bool> _send(String text) async {
    setState(() => _notice = null);
    try {
      await widget.send(text);
    } catch (e) {
      debugPrint('battle log send error: $e');
      if (mounted) setState(() => _notice = failureText('送信できませんでした', e));
      return false;
    }
    unawaited(_reload());
    return true;
  }

  /// 送ったあと、記録を読み直す。だめなときは、送れていることが分かる文章を出す
  /// （同じ発言やコマンドを、もう一度送らせないため）。
  Future<void> _reload() async {
    await Future<void>.delayed(_settleDelay);
    if (!mounted) return;
    try {
      final log = await widget.load();
      if (mounted) setState(() => _log = log);
    } catch (e) {
      debugPrint('battle log reload error: $e');
      if (mounted) setState(() => _notice = '送りましたが、記録を読み直せませんでした');
    }
  }

  @override
  Widget build(BuildContext context) {
    // キーボードが出ているときは、その分だけ窓を上へ上げ、窓の高さも残りの画面に合わせる。
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final height = (MediaQuery.sizeOf(context).height - keyboard) * 0.7;
    final newestFirst = _log.messages.reversed.toList();
    final channel = _log.channel;

    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: GardenPopup(
        height: height,
        margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(
          children: [
            Row(
              children: [
                Icon(Icons.receipt_long_rounded, color: AppColors.raspberry, size: 18),
                const SizedBox(width: 6),
                Text(
                  '戦闘ログ（記録）',
                  style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    channel.isEmpty ? '' : '#$channel',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
                  ),
                ),
                const SizedBox(width: 8),
                Text('${_log.messages.length}件', style: TextStyle(color: AppColors.inkSoft, fontSize: 12)),
              ],
            ),
            Divider(color: AppColors.blush),
            Expanded(
              child: newestFirst.isEmpty
                  ? Center(
                      child: Text('まだ記録がありません', style: TextStyle(color: AppColors.inkSoft)),
                    )
                  // チャットの画面と同じ吹き出しで出す（自分の発言は右）
                  : ListView.builder(
                      itemCount: newestFirst.length,
                      itemBuilder: (_, i) {
                        final m = newestFirst[i];
                        return ChatMessageRow(
                          message: m.withContent(withoutMentions(m.content)),
                        );
                      },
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
            SendBar(
              controller: _textCtrl,
              focusNode: _focusNode,
              hintText: channel.isEmpty
                  ? 'チャットに送る（コマンドも可）'
                  : '#$channel に送る（コマンドも可）',
              buttonIcon: Icons.north_east_rounded,
              onSend: _send,
            ),
          ],
        ),
      ),
    );
  }
}
