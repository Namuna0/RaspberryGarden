import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/character.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/garden_page.dart';
import '../widgets/page_header.dart';
import '../widgets/pill_input_bar.dart';

/// ログイン画面。キャラクター名を入れて、この端末のキャラクターにする。チャットは使わない。
class CharacterLoginPage extends StatefulWidget {
  const CharacterLoginPage({
    super.key,
    required this.session,
    this.active = false,
    this.onOpenMenu,
  });

  final AppSession session;

  /// 今この画面が表示されているか。表示になったとき、いまのキャラクターを読み直す。
  final bool active;

  final VoidCallback? onOpenMenu;

  @override
  State<CharacterLoginPage> createState() => _CharacterLoginPageState();
}

class _CharacterLoginPageState extends State<CharacterLoginPage> {
  final _nameCtrl = TextEditingController();
  final _focusNode = FocusNode();

  CurrentCharacter? _current;
  bool _busy = false;
  String? _message;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _loadCurrent();
  }

  @override
  void didUpdateWidget(covariant CharacterLoginPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // チャットなどでログインが変わった場合に備え、表示になったとき読み直す。
    if (widget.active && !oldWidget.active) _loadCurrent();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _loadCurrent() async {
    try {
      final current = await widget.session.character.current(me: widget.session.userId);
      if (mounted) setState(() => _current = current);
    } catch (e) {
      debugPrint('current character error: $e');
      if (mounted) {
        setState(() {
          _message = _errorText(e);
          _isError = true;
        });
      }
    }
  }

  Future<void> _login() async {
    final name = _nameCtrl.text.trim();
    if (_busy) return;
    if (name.isEmpty) {
      setState(() {
        _message = 'キャラクター名を入力してください。';
        _isError = true;
      });
      return;
    }

    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final loggedIn = await widget.session.character.login(
        appUserId: widget.session.userId,
        name: name,
      );
      if (!mounted) return;
      _nameCtrl.clear();
      setState(() {
        _current = CurrentCharacter(loggedIn: true, name: loggedIn);
        _message = '「$loggedIn」でログインしました。';
        _isError = false;
      });
    } catch (e) {
      debugPrint('login error: $e');
      if (mounted) {
        setState(() {
          _message = _errorText(e);
          _isError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _errorText(Object e) => e is ApiException ? e.message : '通信できませんでした';

  @override
  Widget build(BuildContext context) {
    final current = _current;
    return GardenPage(
      header: PageHeader(
        title: 'ログイン',
        icon: Icons.login_rounded,
        onMenu: widget.onOpenMenu,
      ),
      headerGap: 10,
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: glassCard(opacity: 0.93),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'いまのキャラクター',
                  style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
                ),
                const SizedBox(height: 4),
                Text(
                  current == null
                      ? '確認中…'
                      : current.loggedIn
                          ? (current.name ?? '')
                          : 'まだログインしていません',
                  style: const TextStyle(
                    color: AppColors.raspberry,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'キャラクター名を入力すると、この端末でそのキャラクターを使えるようになります。\n'
                  '（チャットに入力する必要はありません）',
                  style: TextStyle(color: AppColors.inkSoft, fontSize: 12.5, height: 1.6),
                ),
              ],
            ),
          ),
          if (_message != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: glassCard(radius: 14, opacity: 0.93),
              child: Text(
                _message!,
                style: TextStyle(
                  color: _isError ? const Color(0xFFC8254F) : AppColors.ink,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ],
      ),
      footer: [
        PillInputBar(
          controller: _nameCtrl,
          focusNode: _focusNode,
          hintText: 'キャラクター名',
          buttonIcon: Icons.login_rounded,
          onSubmit: _login,
        ),
      ],
    );
  }
}
