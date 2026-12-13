import 'package:flutter/material.dart';

import '../../models/discord_message.dart';
import '../../theme/app_theme.dart';
import '../../utils/clipboard.dart';
import '../../utils/discord_text.dart';
import '../../utils/format.dart';
import '../garden_ornament.dart';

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

  /// この端末の利用者 ID。自分の発言かどうかの判定に使う。
  final String myUserId;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.symmetric(vertical: 10),
      itemCount: messages.length,
      itemBuilder: (context, index) {
        final msg = messages[index];
        return _MessageRow(message: msg, mine: msg.isMine(myUserId));
      },
    );
  }
}

class _MessageRow extends StatelessWidget {
  const _MessageRow({required this.message, required this.mine});

  final DiscordMessage message;
  final bool mine;

  static const double _avatarSize = 39;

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
        padding: EdgeInsets.only(top: 8, bottom: 8, left: mine ? 42 : 1, right: mine ? 1 : 27),
        child: Row(
          mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: mine
              ? [Flexible(child: column)]
              : [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      _Avatar(message: message, size: _avatarSize),
                      const Positioned(right: -2, bottom: -1, child: GardenBlossom(size: 15)),
                    ],
                  ),
                  const SizedBox(width: 8),
                  Flexible(child: column),
                ],
        ),
      ),
    );
  }
}

/// 名前と時刻（吹き出しの上）。自分の発言は右に、ほかの人の発言は左に寄せる。
class _Meta extends StatelessWidget {
  const _Meta({required this.message, required this.mine});

  final DiscordMessage message;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: mine ? 0 : 6, right: mine ? 6 : 0, bottom: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              message.user,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 6),
            child: Icon(Icons.circle, color: AppColors.gilt, size: 3),
          ),
          Text(
            formatClock(message.time),
            style: const TextStyle(
              color: AppColors.inkSoft,
              fontSize: 11.5,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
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
    const tail = Radius.circular(5);
    return Container(
      constraints: const BoxConstraints(maxWidth: 420),
      padding: const EdgeInsets.fromLTRB(14, 9, 14, 10),
      decoration: BoxDecoration(
        color: mine ? null : AppColors.cream.withValues(alpha: 0.97),
        gradient: mine ? AppColors.gradient : null,
        borderRadius: BorderRadius.only(
          topLeft: mine ? radius : tail,
          topRight: mine ? tail : radius,
          bottomLeft: radius,
          bottomRight: radius,
        ),
        border: Border.all(color: mine ? const Color(0xFFA92C52) : const Color(0xFFEDC3CB)),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: mine ? 0.15 : 0.09),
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
    final style = TextStyle(color: textColor, fontSize: 15, height: 1.52);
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
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(9),
        border: Border(left: BorderSide(color: color.withValues(alpha: .38), width: 2)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontFamily: 'monospace',
          fontFamilyFallback: [AppTheme.fontFamily],
          fontSize: 13,
          height: 1.45,
        ),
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
    // 同じ名前にはいつも同じ淡い色を使う。写真がない人同士も見分けやすくする。
    const tints = [Color(0xFFFFDAE0), Color(0xFFE9DFF7), Color(0xFFFFE2C6), Color(0xFFDCEEE0)];
    final tint =
        tints[message.user.runes.fold<int>(0, (sum, char) => (sum * 31 + char) % tints.length)];
    final fallback = ColoredBox(
      color: tint,
      child: Center(
        child: Text(
          initial,
          style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
    );
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.cream,
        border: Border.all(color: AppColors.thread),
        boxShadow: const [BoxShadow(color: Color(0x16572F40), blurRadius: 5, offset: Offset(0, 2))],
      ),
      child: ClipOval(
        child: iconUrl != null && iconUrl.isNotEmpty
            ? Image.network(iconUrl, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback)
            : fallback,
      ),
    );
  }
}
