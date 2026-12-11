import 'package:flutter/material.dart';

import '../../api/api_client.dart';
import '../../api/chat_api.dart';
import '../../models/discord_message.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../pill_input_bar.dart';

/// 戦闘ログ（チャットの記録）。新しいものを上にして確認する。
/// 下の入力欄から、チャットと同じ経路で送れる（コマンドも同じ）。送ったあとは記録を読み直す。
class BattleLogSheet extends StatefulWidget {
  const BattleLogSheet({
    super.key,
    required this.messages,
    required this.chat,
    required this.appUserId,
  });

  /// 開いた時点の記録。
  final List<DiscordMessage> messages;

  /// チャットの読み書き（送信と、記録の読み直しに使う）。
  final ChatApi chat;

  /// 発言する人（アプリの利用者）。
  final String appUserId;

  @override
  State<BattleLogSheet> createState() => _BattleLogSheetState();
}

class _BattleLogSheetState extends State<BattleLogSheet> {
  /// 送ったあと、Bot の返事を待ってから記録を読み直す時間。
  static const _settleDelay = Duration(milliseconds: 800);

  final _textCtrl = TextEditingController();
  final _focusNode = FocusNode();
  late List<DiscordMessage> _messages = widget.messages;
  bool _sending = false;
  String? _notice;

  @override
  void dispose() {
    _textCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  /// 入力欄の文章を、チャットと同じ経路で送る。送れたら入力欄を空にして、記録を読み直す。
  /// 送れなかったときは入力を残して理由を出す。送れたあとの読み直しだけ失敗したときは、
  /// 送れていることが分かる文章にする（同じ発言やコマンドを、もう一度送らせないため）。
  Future<void> _send() async {
    final text = _textCtrl.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _notice = null;
    });
    final notice = await _sendAndReload(text);
    // 待っている間に窓が閉じられていたら、何もしない。
    if (!mounted) return;
    setState(() {
      _sending = false;
      _notice = notice;
    });
    _focusNode.requestFocus();
  }

  /// 送って、記録を読み直す。うまくいったら null、だめなら出す文章を返す。
  Future<String?> _sendAndReload(String text) async {
    try {
      await widget.chat.send(message: text, appUserId: widget.appUserId);
    } catch (e) {
      debugPrint('battle log send error: $e');
      return failureText('送信できませんでした', e);
    }
    if (!mounted) return null;
    _textCtrl.clear();
    try {
      await Future<void>.delayed(_settleDelay);
      final messages = await widget.chat.fetchMessages(me: widget.appUserId);
      if (mounted) setState(() => _messages = messages);
      return null;
    } catch (e) {
      debugPrint('battle log reload error: $e');
      return '送りましたが、記録を読み直せませんでした';
    }
  }

  @override
  Widget build(BuildContext context) {
    // キーボードが出ているときは、その分だけ窓を上へ上げ、窓の高さも残りの画面に合わせる。
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final height = (MediaQuery.sizeOf(context).height - keyboard) * 0.7;
    final newestFirst = _messages.reversed.toList();

    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: Container(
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
                Text('${_messages.length}件', style: const TextStyle(color: AppColors.inkSoft, fontSize: 12)),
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
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final m = newestFirst[i];
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${m.user}  ${formatClock(m.time)}',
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
            if (_notice != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  _notice!,
                  style: const TextStyle(color: AppColors.raspberry, fontSize: 12),
                ),
              ),
            const SizedBox(height: 6),
            PillInputBar(
              controller: _textCtrl,
              focusNode: _focusNode,
              hintText: 'チャットに送る（コマンドも可）',
              buttonIcon: Icons.north_east_rounded,
              onSubmit: _send,
            ),
          ],
        ),
      ),
    );
  }
}
