import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../controllers/chat_controller.dart';
import '../models/command_catalog.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/character/character_login_form.dart';
import '../widgets/chat/chat_message_list.dart';
import '../widgets/chat/chat_target_switch.dart';
import '../widgets/command_list_sheet.dart';
import '../widgets/garden_page.dart';
import '../widgets/page_header.dart';
import '../widgets/pill_input_bar.dart';

/// チャット画面。Discord の部屋の発言を読み、ここから発言できる。
/// 発言する場所は、Bot の部屋（仮置きのチャンネル）と今いるエリアのチャンネルから選べる。
class ChatPage extends StatefulWidget {
  const ChatPage({
    super.key,
    required this.session,
    this.active = true,
    this.onOpenMenu,
  });

  final AppSession session;

  /// 表示中で、アプリが前に出ているか。隠れている間は発言を読み直さない。
  final bool active;

  /// 見出しのメニューボタンで、横のメニューを開く。
  final VoidCallback? onOpenMenu;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  late final ChatController _chat = ChatController(
    chat: widget.session.chat,
    userId: widget.session.userId,
    adventure: widget.session.adventure,
  )
    ..active = widget.active
    ..addListener(_scrollToEnd);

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
  void didUpdateWidget(covariant ChatPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _chat.active = widget.active;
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
    final sent = await _submit(text);
    if (!mounted) return;
    // 送れなかったときは、打った文章を入力欄に戻す（待っている間に次の文章を打っていたら、そちらを残す）。
    if (!sent && _textCtrl.text.isEmpty) {
      _textCtrl
        ..text = text
        ..selection = TextSelection.collapsed(offset: text.length);
    }
    _focusNode.requestFocus();
  }

  /// 発言（コマンドも同じ）を送る。送れたら true。失敗したときは知らせて false を返す。入力欄の文字は触らない。
  Future<bool> _submit(String text) async {
    try {
      await _chat.sendMessage(text);
      return true;
    } catch (e) {
      debugPrint('sendMessage error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failureText('送信に失敗しました', e))),
        );
      }
      return false;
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
          _submit(command);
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
          _insertText(text);
        },
      ),
    );
  }

  /// 入力欄の今の位置（選んでいる文字があれば、その代わり）に書き足す。
  void _insertText(String text) {
    final value = _textCtrl.value;
    final selection = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    _textCtrl.value = TextEditingValue(
      text: value.text.replaceRange(selection.start, selection.end, text),
      selection: TextSelection.collapsed(offset: selection.start + text.length),
    );
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return GardenPage(
      // 発言者名と時刻はカードの外にあるため、背景の線画を薄める。
      backgroundTint: AppColors.wallpaperTint,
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
        builder: (context, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 4),
              child: ChatTargetSwitch(
                target: _chat.target,
                onChanged: (value) {
                  _chat.selectTarget(value);
                  _focusNode.requestFocus();
                },
              ),
            ),
            // 読み直せないとき（つながらないなど）は、ほかの画面と同じく上に知らせを出す
            if (_chat.error case final error?)
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: _ErrorCard(
                  message: error,
                  onRetry: _chat.refreshMessages,
                ),
              ),
            Expanded(
              // 今いるエリアは、ログインしたキャラクターのエリア。ログインしていなければ、ここでログインする
              child: _chat.target == ChatTarget.area && _chat.needsLogin
                  ? _AreaLogin(
                      session: widget.session,
                      onLoggedIn: (_) => _chat.refreshMessages(),
                    )
                  : ChatMessageList(
                      messages: _chat.messages,
                      scrollController: _scrollCtrl,
                    ),
            ),
          ],
        ),
      ),
      footer: [
        Row(
          children: [
            CommandListButton(onTap: _openCommands),
            const SizedBox(width: 8),
            Expanded(
              // 入力欄の案内に、今の発言の場所を出す
              child: ListenableBuilder(
                listenable: _chat,
                builder: (context, _) => PillInputBar(
                  controller: _textCtrl,
                  focusNode: _focusNode,
                  hintText: _chat.target == ChatTarget.area
                      ? '今いるエリアに発言'
                      : 'Botの部屋に発言',
                  buttonIcon: Icons.send_rounded,
                  onSubmit: _send,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// 今いるエリアを選んでいて、ログインしていないとき：キャラクター名でログインする欄。
class _AreaLogin extends StatelessWidget {
  const _AreaLogin({required this.session, required this.onLoggedIn});

  final AppSession session;
  final ValueChanged<String> onLoggedIn;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.only(top: 12, bottom: 12),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          decoration: descriptionCard(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '今いるエリアの会話を読むには、キャラクターにログインしてください。',
                style: TextStyle(fontSize: 13, color: AppColors.ink),
              ),
              const SizedBox(height: 12),
              CharacterLoginForm(session: session, onLoggedIn: onLoggedIn),
            ],
          ),
        ),
      );
}

/// 読み直せないときの知らせ（ほかの画面と同じ見た目）。
class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        decoration: descriptionCard(),
        child: Row(
          children: [
            Icon(Icons.cloud_off_rounded, color: AppColors.inkSoft),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: TextStyle(fontSize: 13, color: AppColors.ink),
              ),
            ),
            TextButton(onPressed: onRetry, child: const Text('再読み込み')),
          ],
        ),
      );
}
