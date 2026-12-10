import 'package:flutter/material.dart';

import '../../models/discord_message.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';

/// 戦闘ログ（チャットの記録）。新しいものを上にして確認する。
class BattleLogSheet extends StatelessWidget {
  const BattleLogSheet({super.key, required this.messages});

  final List<DiscordMessage> messages;

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height * 0.7;
    final newestFirst = messages.reversed.toList();

    return Container(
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
              Text('${messages.length}件', style: const TextStyle(color: AppColors.inkSoft, fontSize: 12)),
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
        ],
      ),
    );
  }
}
