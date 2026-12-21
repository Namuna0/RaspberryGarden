import 'package:flutter/material.dart';

import '../../api/api_client.dart';
import '../../session/app_session.dart';
import '../../theme/app_theme.dart';
import '../battle/battle_controls.dart';
import 'sheet_parts.dart';

/// ログインの入力（キャラクター名を入れて、この端末のキャラクターにする）。チャットは使わない。
/// ステータス・所有品・装備の画面の中（未ログインのとき）と、キャラクターを切り替える窓で使う。
class CharacterLoginForm extends StatefulWidget {
  const CharacterLoginForm({
    super.key,
    required this.session,
    required this.onLoggedIn,
    this.currentName = '',
  });

  final AppSession session;

  /// 今のキャラクターの名前（未ログインなら空）。
  final String currentName;

  /// ログインできたときに、キャラクターの名前を渡す。
  final ValueChanged<String> onLoggedIn;

  @override
  State<CharacterLoginForm> createState() => _CharacterLoginFormState();
}

class _CharacterLoginFormState extends State<CharacterLoginForm> {
  final _name = TextEditingController();
  final _password = TextEditingController();

  /// パスワードの欄を出すか（パスワードのあるキャラクターだと分かってから出す）。
  bool _needPassword = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final name = _name.text.trim();
    if (_busy) return;
    if (name.isEmpty) {
      setState(() => _error = 'キャラクター名を入力してください。');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final loggedIn = await widget.session.character.login(
        appUserId: widget.session.userId,
        name: name,
        password: _needPassword ? _password.text : '',
      );
      if (!mounted) return;
      widget.onLoggedIn(loggedIn);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        // パスワードのあるキャラクターなら、パスワードの欄を出す
        if (e.data?['passwordRequired'] == true) _needPassword = true;
        _error = e.message;
      });
    } catch (e) {
      debugPrint('login error: $e');
      if (mounted) setState(() => _error = '通信できませんでした');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.currentName;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          current.isEmpty
              ? 'キャラクター名を入力すると、この端末でそのキャラクターを使えるようになります。'
              : '今のキャラクター：$current\n別のキャラクター名を入力すると、切り替わります。',
          style: sheetHint,
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _name,
          enabled: !_busy,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _login(),
          // 名前を変えたら、パスワードはそのキャラクターのものではないので消す
          onChanged: (_) {
            if (!_needPassword) return;
            setState(() {
              _needPassword = false;
              _password.clear();
            });
          },
          decoration: sheetField('キャラクター名'),
        ),
        if (_needPassword) ...[
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('login-password'),
            controller: _password,
            enabled: !_busy,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _login(),
            decoration: sheetField('パスワード'),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(
            _error!,
            style: TextStyle(color: AppColors.danger, fontSize: 12.5),
          ),
        ],
        const SizedBox(height: 12),
        BattlePillButton(
          label: _busy ? 'ログイン中…' : 'ログイン',
          style: 'primary',
          onTap: _busy ? null : _login,
        ),
      ],
    );
  }
}

/// キャラクターを切り替える窓を開く。ログインできたら、その名前を返す（閉じただけなら null）。
Future<String?> openLoginSheet(
  BuildContext context,
  AppSession session, {
  String currentName = '',
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => SheetShell(
      title: currentName.isEmpty ? 'ログイン' : 'キャラクターを切り替え',
      child: CharacterLoginForm(
        session: session,
        currentName: currentName,
        onLoggedIn: (name) => Navigator.of(sheetContext).pop(name),
      ),
    ),
  );
}
