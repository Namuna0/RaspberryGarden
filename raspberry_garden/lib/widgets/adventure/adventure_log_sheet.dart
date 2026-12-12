import 'dart:async';

import 'package:flutter/material.dart';

import '../../api/adventure_api.dart';
import '../../models/discord_message.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';

/// 冒険のログ（現在地のエリアのチャンネルの記録）。新しいものを上にして確認する。
/// 開いている間は、少しごとに読み直す（宣言の結果が届いたら出す）。
class AdventureLogSheet extends StatefulWidget {
  const AdventureLogSheet({
    super.key,
    required this.initial,
    required this.load,
  });

  /// 開いた時点の記録。
  final AdventureLog initial;

  /// 記録を読み直す。
  final Future<AdventureLog> Function() load;

  @override
  State<AdventureLogSheet> createState() => _AdventureLogSheetState();
}

class _AdventureLogSheetState extends State<AdventureLogSheet> {
  static const _interval = Duration(seconds: 3);
  static final _mention = RegExp(r'<@[!&]?\d+>\s*');

  late AdventureLog _log = widget.initial;
  Timer? _timer;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(_interval, (_) => _reload());
  }

  @override
  void dispose() {
    _timer?.cancel();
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

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height * 0.7;
    final newestFirst = _log.messages.reversed.toList();
    return Container(
      height: height,
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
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
                style: const TextStyle(color: AppColors.inkSoft, fontSize: 12),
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
                    itemBuilder: (_, i) {
                      final m = newestFirst[i];
                      return _LogEntry(message: m, mention: _mention);
                    },
                  ),
          ),
        ],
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
