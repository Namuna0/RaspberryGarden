import 'package:flutter/material.dart';
import '../models/discord_message.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_helpers.dart';

class ChatMessageList extends StatelessWidget {
  const ChatMessageList({
    super.key,
    required this.messages,
    required this.scrollController,
    required this.isMyMessage,
  });

  final List<DiscordMessage> messages;
  final ScrollController scrollController;
  final bool Function(DiscordMessage message) isMyMessage;

  static const double _avatarSize = 36;

  String _formatTime(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  String _normalizeDiscordText(String text) {
    return text
        .replaceAll(':game_die:', '🎲')
        .replaceAll(':smile:', '😄')
        .replaceAll(':heart:', '❤️');
  }

  Widget _buildAvatar(DiscordMessage msg) {
    final iconUrl = msg.iconUrl;
    final initial = msg.user.trim().isEmpty ? '?' : msg.user.trim().characters.first;

    return Container(
      width: _avatarSize,
      height: _avatarSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppColors.gradient,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: [
          BoxShadow(color: AppColors.raspberry.withValues(alpha: 0.18), blurRadius: 6),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: iconUrl != null && iconUrl.isNotEmpty
          ? Image.network(
              iconUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _initial(initial),
            )
          : _initial(initial),
    );
  }

  Widget _initial(String initial) => Center(
        child: Text(
          initial,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
        ),
      );

  Widget _buildBubble(DiscordMessage msg, bool mine, String content) {
    const radius = Radius.circular(18);
    const tail = Radius.circular(4);
    return Container(
      constraints: const BoxConstraints(maxWidth: 420),
      padding: const EdgeInsets.fromLTRB(14, 9, 14, 10),
      decoration: BoxDecoration(
        color: mine ? null : AppColors.cream.withValues(alpha: 0.92),
        gradient: mine ? AppColors.gradient : null,
        borderRadius: BorderRadius.only(
          topLeft: mine ? radius : tail,
          topRight: mine ? tail : radius,
          bottomLeft: radius,
          bottomRight: radius,
        ),
        border: mine ? null : Border.all(color: Colors.white, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.raspberry.withValues(alpha: mine ? 0.25 : 0.12),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Text(
        content,
        style: TextStyle(
          color: mine ? Colors.white : AppColors.ink,
          fontSize: 14.5,
          height: 1.5,
        ),
      ),
    );
  }

  /// 名前と時刻（吹き出しの上）。自分の発言は時刻だけを右に寄せる。
  Widget _buildMeta(DiscordMessage msg, bool mine) {
    final time = Text(
      _formatTime(msg.time.toLocal()),
      style: const TextStyle(color: AppColors.inkSoft, fontSize: 11),
    );
    if (mine) return Padding(padding: const EdgeInsets.only(right: 6, bottom: 3), child: time);
    return Padding(
      padding: const EdgeInsets.only(left: 6, bottom: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              msg.user,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.raspberry, fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 6),
          time,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: messages.length,
      itemBuilder: (context, index) {
        final msg = messages[index];
        final mine = isMyMessage(msg);
        final content = _normalizeDiscordText(msg.content);

        final column = Column(
          crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            _buildMeta(msg, mine),
            _buildBubble(msg, mine, content),
          ],
        );

        return GestureDetector(
          onLongPress: () => copyToClipboard(context, content),
          child: Padding(
            padding: EdgeInsets.only(top: 6, bottom: 6, left: mine ? 48 : 0, right: mine ? 0 : 32),
            child: Row(
              mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: mine
                  ? [Flexible(child: column)]
                  : [
                      _buildAvatar(msg),
                      const SizedBox(width: 8),
                      Flexible(child: column),
                    ],
            ),
          ),
        );
      },
    );
  }
}
