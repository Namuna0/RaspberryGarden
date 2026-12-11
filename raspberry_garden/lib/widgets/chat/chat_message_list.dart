import 'package:flutter/material.dart';

import '../../models/discord_message.dart';
import '../../theme/app_theme.dart';
import '../../utils/clipboard.dart';
import '../../utils/discord_text.dart';
import '../../utils/format.dart';

/// Discord の絵文字の名前を、表示できる絵文字に置き換える。
String normalizeDiscordText(String text) {
  return text
      .replaceAll(':game_die:', '🎲')
      .replaceAll(':smile:', '😄')
      .replaceAll(':heart:', '❤️');
}

/// チャットの発言の一覧。自分の発言は右、ほかの人の発言は左に出す。
class ChatMessageList extends StatelessWidget {
  const ChatMessageList({
    super.key,
    required this.messages,
    required this.scrollController,
    required this.myUserId,
  });

  final List<DiscordMessage> messages;
  final ScrollController scrollController;

  /// この端末の利用者 ID。これと一致する発言が自分の発言になる。
  final String myUserId;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: messages.length,
      itemBuilder: (context, index) {
        final msg = messages[index];
        return _MessageRow(message: msg, mine: msg.appUserId == myUserId);
      },
    );
  }
}

class _MessageRow extends StatelessWidget {
  const _MessageRow({required this.message, required this.mine});

  final DiscordMessage message;
  final bool mine;

  static const double _avatarSize = 36;

  @override
  Widget build(BuildContext context) {
    final content = normalizeDiscordText(message.content);
    final column = Column(
      crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        _Meta(message: message, mine: mine),
        _Bubble(content: content, mine: mine),
      ],
    );

    return GestureDetector(
      onLongPress: () => copyToClipboard(context, plainDiscordText(content)),
      child: Padding(
        padding: EdgeInsets.only(top: 6, bottom: 6, left: mine ? 48 : 0, right: mine ? 0 : 32),
        child: Row(
          mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: mine
              ? [Flexible(child: column)]
              : [
                  _Avatar(message: message, size: _avatarSize),
                  const SizedBox(width: 8),
                  Flexible(child: column),
                ],
        ),
      ),
    );
  }
}

/// 名前と時刻（吹き出しの上）。自分の発言は時刻だけを右に寄せる。
class _Meta extends StatelessWidget {
  const _Meta({required this.message, required this.mine});

  final DiscordMessage message;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final time = Text(
      formatClock(message.time),
      style: const TextStyle(color: AppColors.inkSoft, fontSize: 11),
    );
    if (mine) {
      return Padding(
        padding: const EdgeInsets.only(right: 6, bottom: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                message.user,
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
    return Padding(
      padding: const EdgeInsets.only(left: 6, bottom: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              message.user,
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
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.content, required this.mine});

  final String content;
  final bool mine;

  @override
  Widget build(BuildContext context) {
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
      child: _DiscordContent(content: content, mine: mine),
    );
  }
}

/// Discord の発言の中身。コードブロックは囲みを見せずに等幅の欄にし、太字と `コード` を見た目に直す。
class _DiscordContent extends StatelessWidget {
  const _DiscordContent({required this.content, required this.mine});

  final String content;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final textColor = mine ? Colors.white : AppColors.ink;
    final codeBackground = mine
        ? Colors.white.withValues(alpha: 0.22)
        : AppColors.blush.withValues(alpha: 0.45);
    final style = TextStyle(color: textColor, fontSize: 14.5, height: 1.5);
    final parts = splitDiscordCodeBlocks(content);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < parts.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          if (parts[i] is DiscordCodePart)
            _CodeBlock(text: parts[i].text, color: textColor, background: codeBackground)
          else
            Text.rich(discordInlineSpan(parts[i].text, style, codeColor: codeBackground)),
        ],
      ],
    );
  }
}

/// コードブロック。スマホで読めるよう、長い行は折り返す。
class _CodeBlock extends StatelessWidget {
  const _CodeBlock({required this.text, required this.color, required this.background});

  final String text;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(10)),
      child: Text(
        text,
        style: TextStyle(color: color, fontFamily: 'monospace', fontSize: 12.5, height: 1.45),
      ),
    );
  }
}

/// 発言者の丸いアイコン。画像が無い・読めないときは名前の頭文字を出す。
class _Avatar extends StatelessWidget {
  const _Avatar({required this.message, required this.size});

  final DiscordMessage message;
  final double size;

  @override
  Widget build(BuildContext context) {
    final iconUrl = message.iconUrl;
    final initial = initialOf(message.user);
    final fallback = Center(
      child: Text(
        initial,
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
      ),
    );

    // 白い枠は画像の上に重ねて描く（画像を枠の内側に縮めると、枠との間に白い隙間が見えるため）
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppColors.gradient,
        boxShadow: [
          BoxShadow(color: AppColors.raspberry.withValues(alpha: 0.18), blurRadius: 6),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox.expand(
        child: iconUrl != null && iconUrl.isNotEmpty
            ? Image.network(
                iconUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              )
            : fallback,
      ),
    );
  }
}
