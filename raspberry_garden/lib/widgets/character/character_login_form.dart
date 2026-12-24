import 'package:flutter/material.dart';

import '../../api/api_client.dart';
import '../../models/character_creation.dart';
import '../../session/app_session.dart';
import '../../theme/app_theme.dart';
import '../battle/battle_controls.dart';
import 'player_record_dialog.dart';
import 'sheet_parts.dart';

/// ログインの入力（キャラクター名を入れて、この端末のキャラクターにする）。チャットは使わない。
/// ステータス・所有品・装備の画面の中（未ログインのとき）と、キャラクターを切り替える窓で使う。
class CharacterLoginForm extends StatefulWidget {
  const CharacterLoginForm({
    super.key,
    required this.session,
    required this.onLoggedIn,
    this.currentName = '',
    this.onLoggedOut,
  });

  final AppSession session;

  /// ログアウトしたとき。渡されていて、ログイン中なら、ログアウトのボタンを出す。
  final VoidCallback? onLoggedOut;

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
        // ログイン中なら、プレイヤー記録（ユーザー名とキャラクターの枠）を見られる
        if (current.isNotEmpty)
          Center(
            child: TextButton.icon(
              onPressed: _busy
                  ? null
                  : () => showPlayerRecord(context, widget.session),
              icon: const Icon(Icons.auto_stories_rounded, size: 18),
              label: const Text('プレイヤー記録'),
            ),
          ),
        // ログイン中なら、今のキャラクターのパスワードを決められる
        if (current.isNotEmpty)
          Center(
            child: TextButton.icon(
              onPressed: _busy
                  ? null
                  : () => showDialog<void>(
                      context: context,
                      builder: (_) => CharacterPasswordDialog(
                        session: widget.session,
                        name: current,
                      ),
                    ),
              icon: const Icon(Icons.key_rounded, size: 18),
              label: const Text('今のキャラクターのパスワードを設定'),
            ),
          ),
        if (current.isNotEmpty && widget.onLoggedOut != null)
          Center(
            child: TextButton.icon(
              onPressed: _busy
                  ? null
                  : () async {
                      final done = await confirmLogout(
                        context,
                        widget.session,
                        current,
                      );
                      if (done && mounted) widget.onLoggedOut!();
                    },
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('ログアウト'),
            ),
          ),
      ],
    );
  }
}

/// ログインしていないページに出す、見出し付きのログインのカード。
class CharacterLoginCard extends StatelessWidget {
  const CharacterLoginCard({
    super.key,
    required this.session,
    required this.onLoggedIn,
  });

  final AppSession session;
  final ValueChanged<String> onLoggedIn;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: SingleChildScrollView(
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
        decoration: descriptionCard(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'ログイン',
              style: TextStyle(
                color: AppColors.raspberry,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            CharacterLoginForm(session: session, onLoggedIn: onLoggedIn),
          ],
        ),
      ),
    ),
  );
}

/// 確かめてから、この端末をログアウトする。できたら true（できなければ理由を窓で見せる）。
Future<bool> confirmLogout(
  BuildContext context,
  AppSession session,
  String name,
) async {
  final ok = await confirmAction(
    context,
    title: 'ログアウト',
    body:
        '「$name」からログアウトしますか？\n'
        'キャラクターの記録は消えません。キャラクター名（設定していればパスワードも）を入れると、またログインできます。',
    action: 'ログアウトする',
  );
  if (!ok) return false;
  try {
    await session.character.logout(appUserId: session.userId);
    return true;
  } catch (e) {
    debugPrint('logout error: $e');
    if (context.mounted) {
      await showRunResult(
        context,
        title: 'ログアウト',
        ok: false,
        message: failureText('ログアウトできませんでした', e),
        record: '',
      );
    }
    return false;
  }
}

/// キャラクターを切り替える窓を開く。ログインできたら、その名前を返す（閉じただけなら null、ログアウトしたら空）。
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
        onLoggedOut: () => Navigator.of(sheetContext).pop(''),
      ),
    ),
  );
}

/// ログイン中のキャラクターのパスワードを決める・変える窓。結果は窓の中に出す。
class CharacterPasswordDialog extends StatefulWidget {
  const CharacterPasswordDialog({
    super.key,
    required this.session,
    required this.name,
  });

  final AppSession session;
  final String name;

  @override
  State<CharacterPasswordDialog> createState() =>
      _CharacterPasswordDialogState();
}

class _CharacterPasswordDialogState extends State<CharacterPasswordDialog> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();

  /// もうパスワードがあるか（確かめるまで null）。
  bool? _has;
  bool _busy = false;
  bool _done = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final has = await widget.session.character.hasPassword(
        me: widget.session.userId,
      );
      if (mounted) setState(() => _has = has);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        // 確かめられなければ、今のパスワードの欄も出しておく
        _has = true;
        _error = failureText('パスワードの有無を確かめられませんでした', e);
      });
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    final next = _next.text;
    final problem =
        creationPasswordProblem(next) ??
        (next == _again.text ? null : '確認のパスワードが違います。');
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.session.character.setPassword(
        appUserId: widget.session.userId,
        next: next,
        current: _current.text,
      );
      if (mounted) setState(() => _done = true);
    } catch (e) {
      if (mounted) setState(() => _error = failureText('設定できませんでした', e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(TextEditingController controller, String label, String key) =>
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: TextField(
          key: ValueKey(key),
          controller: controller,
          enabled: !_busy,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          maxLength: creationPasswordMax,
          decoration: InputDecoration(labelText: label, counterText: ''),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final has = _has;
    return AlertDialog(
      icon: Icon(Icons.key_rounded, color: AppColors.raspberry, size: 36),
      title: Text(_done ? 'パスワードを設定しました' : 'パスワードを設定'),
      content: SingleChildScrollView(
        child: _done
            ? Text(
                '「${widget.name}」の次からのログインには、このパスワードが要ります。忘れないように控えておいてください。',
              )
            : has == null
            ? const Center(child: CircularProgressIndicator())
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '「${widget.name}」のログインに使うパスワードです'
                    '（$creationPasswordMin〜$creationPasswordMax文字・空白なし）。',
                  ),
                  if (has) _field(_current, '今のパスワード', 'password-current'),
                  _field(_next, '新しいパスワード', 'password-new'),
                  _field(_again, '新しいパスワード（確認）', 'password-again'),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _error!,
                      style: TextStyle(color: AppColors.danger, fontSize: 12.5),
                    ),
                  ],
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(_done ? 'とじる' : 'やめる'),
        ),
        if (!_done && has != null)
          TextButton(
            onPressed: _busy ? null : _submit,
            child: Text(_busy ? '設定しています…' : '設定する'),
          ),
      ],
    );
  }
}
