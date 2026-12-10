import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../routes/character_api.dart';
import '../routes/white_fade.dart';
import '../services/app_user_service.dart';
import '../theme/app_theme.dart';
import '../widgets/page_header.dart';
import '../widgets/pill_input_bar.dart';

/// ログイン画面。キャラクター名を入れて、この端末のキャラクターにする。チャットは使わない。
class CharacterLoginPage extends StatefulWidget {
  const CharacterLoginPage({super.key, this.active = false, this.onOpenMenu});

  /// 今この画面が表示されているか。表示になったとき、いまのキャラクターを読み直す。
  final bool active;
  final VoidCallback? onOpenMenu;

  @override
  State<CharacterLoginPage> createState() => _CharacterLoginPageState();
}

class _CharacterLoginPageState extends State<CharacterLoginPage> with SingleTickerProviderStateMixin {
  late final AnimationController _fade;
  final _nameCtrl = TextEditingController();
  final _focusNode = FocusNode();
  String? _appUserId;
  CurrentCharacter? _current;
  bool _busy = false;
  String? _message;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _fade = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
      value: 1.0,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await _fade.reverse().timeout(const Duration(milliseconds: 500), onTimeout: () {});
      _appUserId = await AppUserService.getOrCreateAppUserId();
      await _loadCurrent();
    });
  }

  @override
  void didUpdateWidget(covariant CharacterLoginPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // チャットなどでログインが変わった場合に備え、表示になったとき読み直す。
    if (widget.active && !oldWidget.active) _loadCurrent();
  }

  @override
  void dispose() {
    _fade.dispose();
    _nameCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _loadCurrent() async {
    final me = _appUserId;
    if (me == null) return;
    try {
      final current = await fetchCurrentCharacter(
        baseUrl: AppConfig.baseUrl,
        apiKey: AppConfig.apiKey,
        appUserId: me,
      );
      if (mounted) setState(() => _current = current);
    } catch (e) {
      debugPrint('current character error: $e');
      if (mounted) {
        setState(() {
          _message = '通信できませんでした';
          _isError = true;
        });
      }
    }
  }

  Future<void> _login() async {
    final me = _appUserId;
    final name = _nameCtrl.text.trim();
    if (me == null || _busy) return;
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
      final loggedIn = await loginCharacter(
        baseUrl: AppConfig.baseUrl,
        apiKey: AppConfig.apiKey,
        appUserId: me,
        name: name,
      );
      if (!mounted) return;
      _nameCtrl.clear();
      setState(() {
        _current = CurrentCharacter(loggedIn: true, name: loggedIn);
        _message = '「$loggedIn」でログインしました。';
        _isError = false;
      });
    } on CharacterApiException catch (e) {
      if (mounted) {
        setState(() {
          _message = e.message;
          _isError = true;
        });
      }
    } catch (e) {
      debugPrint('login error: $e');
      if (mounted) {
        setState(() {
          _message = '通信できませんでした';
          _isError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = _current;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/main.png', fit: BoxFit.cover),
          Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PageHeader(title: 'ログイン', icon: Icons.login_rounded, onMenu: widget.onOpenMenu),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: glassCard(opacity: 0.93),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('いまのキャラクター',
                              style: TextStyle(color: AppColors.inkSoft, fontSize: 12)),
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
                    const Spacer(),
                    Material(
                      color: Colors.transparent,
                      child: PillInputBar(
                        controller: _nameCtrl,
                        focusNode: _focusNode,
                        hintText: 'キャラクター名',
                        buttonIcon: Icons.login_rounded,
                        onSubmit: _login,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          WhiteFadeOverlay(animation: _fade, curve: Curves.easeOut),
        ],
      ),
    );
  }
}
