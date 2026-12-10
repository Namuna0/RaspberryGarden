import 'package:flutter/material.dart';

import '../controllers/chat_controller.dart';
import '../session/app_session.dart';
import '../widgets/chat/chat_message_list.dart';
import '../widgets/garden_page.dart';
import '../widgets/page_header.dart';
import '../widgets/pill_input_bar.dart';

/// チャット画面。Discord の部屋の発言を読み、ここから発言できる。
class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.session, this.onOpenMenu});

  final AppSession session;

  /// 見出しのメニューボタンで、横のメニューを開く。
  final VoidCallback? onOpenMenu;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  late final ChatController _chat = ChatController(
    chat: widget.session.chat,
    userId: widget.session.userId,
  )..addListener(_scrollToEnd);

  final _textCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _chat.initialize().then((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _chat.dispose();
    _textCtrl.dispose();
    _scrollCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  /// 発言や channel 名が変わったら、一番下へ滑らかに移動する。
  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send() async {
    final text = _textCtrl.text.trim();
    if (text.isEmpty) return;

    _textCtrl.clear();

    try {
      await _chat.sendMessage(text);
    } catch (e) {
      debugPrint('sendMessage error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('送信に失敗しました: $e')),
        );
      }
    }

    if (mounted) _focusNode.requestFocus();
  }

  /// 背景の絵をタップすると、絵を大きく見られる。
  void _openImageDialog(String assetPath) {
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black54,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(24),
          child: GestureDetector(
            onTap: () => Navigator.of(dialogContext).pop(),
            child: InteractiveViewer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(assetPath, fit: BoxFit.contain),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return GardenPage(
      onBackgroundTap: () => _openImageDialog('assets/images/dialog.png'),
      headerGap: 0,
      header: ListenableBuilder(
        listenable: _chat,
        builder: (context, _) => PageHeader(
          title: _chat.channelName.isEmpty ? 'チャット' : _chat.channelName,
          icon: Icons.chat_bubble_rounded,
          onMenu: widget.onOpenMenu,
        ),
      ),
      body: ListenableBuilder(
        listenable: _chat,
        builder: (context, _) => ChatMessageList(
          messages: _chat.messages,
          scrollController: _scrollCtrl,
          myUserId: widget.session.userId,
        ),
      ),
      footer: [
        PillInputBar(
          controller: _textCtrl,
          focusNode: _focusNode,
          hintText: 'メッセージを入力',
          buttonIcon: Icons.send_rounded,
          onSubmit: _send,
        ),
      ],
    );
  }
}
