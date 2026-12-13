import 'dart:async';

import 'package:flutter/material.dart';

import '../../api/adventure_api.dart';
import '../../api/api_client.dart';
import '../../models/discord_message.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_lifecycle.dart';
import '../../utils/format.dart';
import '../pill_input_bar.dart';

/// 冒険のログ（現在地のエリアのチャンネルの記録）。新しいものを上にして確認する。
/// 開いている間は、少しごとに読み直す（宣言の結果が届いたら出す）。
/// 下の入力欄から、そのチャンネルに発言できる（バトルのログと同じく、コマンドも送れる）。
class AdventureLogSheet extends StatefulWidget {
  const AdventureLogSheet({
    super.key,
    required this.initial,
    required this.load,
    required this.send,
  });

  /// 開いた時点の記録。
  final AdventureLog initial;

  /// 記録を読み直す。
  final Future<AdventureLog> Function() load;

  /// 発言を送る（現在地のエリアのチャンネルへ）。
  final Future<void> Function(String message) send;

  @override
  State<AdventureLogSheet> createState() => _AdventureLogSheetState();
}

class _AdventureLogSheetState extends State<AdventureLogSheet> {
  static const _interval = Duration(seconds: 3);

  /// 送ったあと、Bot の返事を待ってから記録を読み直す時間。
  static const _settleDelay = Duration(milliseconds: 800);
  static final _mention = RegExp(r'<@[!&]?\d+>\s*');

  final _textCtrl = TextEditingController();
  final _focusNode = FocusNode();
  late AdventureLog _log = widget.initial;
  Timer? _timer;
  bool _loading = false;
  bool _sending = false;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(_interval, (_) {
      // アプリが裏に回っている（隠れている）間は読み直さない
      if (appInForeground(WidgetsBinding.instance.lifecycleState)) _reload();
    });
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
      if (mounted) setState(() => _log = log);
    } catch (e) {
      debugPrint('adventure log reload error: $e');
    } finally {
      _loading = false;
    }
  }

  /// 入力欄の文章を送る。送れたら入力欄を空にして、少し待って記録を読み直す。
  /// 送れなかったときは入力を残して理由を出す。
  Future<void> _send() async {
    final text = _textCtrl.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _notice = null;
    });
    String? notice;
    try {
      await widget.send(text);
      _textCtrl.clear();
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

  @override
  Widget build(BuildContext context) {
    // キーボードが出ているときは、その分だけ窓を上へ上げ、窓の高さも残りの画面に合わせる。
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final height = (MediaQuery.sizeOf(context).height - keyboard) * 0.7;
    final newestFirst = _log.messages.reversed.toList();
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
                const Icon(
                  Icons.receipt_long_rounded,
                  color: AppColors.raspberry,
                  size: 18,
                ),
                const SizedBox(width: 6),
                const Text(
                  '冒険ログ',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _log.channel.isEmpty ? '' : '#${_log.channel}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.inkSoft,
                      fontSize: 12,
                    ),
                  ),
                ),
                Text(
                  '${_log.messages.length}件',
                  style: const TextStyle(
                    color: AppColors.inkSoft,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const Divider(color: AppColors.blush),
            Expanded(
              child: newestFirst.isEmpty
                  ? const Center(
                      child: Text(
                        'まだ記録がありません',
                        style: TextStyle(color: AppColors.inkSoft),
                      ),
                    )
                  : ListView.separated(
                      itemCount: newestFirst.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) =>
                          _LogEntry(message: newestFirst[i], mention: _mention),
                    ),
            ),
            if (_notice != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  _notice!,
                  style: const TextStyle(
                    color: AppColors.raspberry,
                    fontSize: 12,
                  ),
                ),
              ),
            const SizedBox(height: 6),
            PillInputBar(
              controller: _textCtrl,
              focusNode: _focusNode,
              hintText: _log.channel.isEmpty
                  ? 'エリアのチャンネルに送る（コマンドも可）'
                  : '#${_log.channel} に送る（コマンドも可）',
              buttonIcon: Icons.north_east_rounded,
              onSubmit: _send,
            ),
          ],
        ),
      ),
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
