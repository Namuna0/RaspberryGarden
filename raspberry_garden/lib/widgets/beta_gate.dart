import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../pages/home_page.dart';
import '../theme/app_theme.dart';
import 'battle/battle_controls.dart';
import 'character/sheet_parts.dart';

/// β版のあいだだけの、ホームの前の合言葉。合うまで [child]（ホームなど全部の画面）を作らない。
/// 一度合えば、この端末では次から聞かない。
///
/// 外すとき：splash_page.dart の BetaGate( … ) を中の AppShell だけにして、このファイルとテスト（beta_gate_test.dart）を消す。
class BetaGate extends StatefulWidget {
  const BetaGate({super.key, required this.child});

  /// 新しい人を入れないための目印で、秘密を守るものではない（アプリの中を調べれば読める）。
  static const password = 'むに';

  final Widget child;

  @override
  State<BetaGate> createState() => _BetaGateState();
}

class _BetaGateState extends State<BetaGate> {
  static const _key = 'beta_gate_password';

  final _input = TextEditingController();

  /// 合言葉が合っているか（保存した分を読むまで null）。
  bool? _open;
  bool _wrong = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    String? saved;
    try {
      saved = (await SharedPreferences.getInstance()).getString(_key);
    } catch (e) {
      debugPrint('beta gate load error: $e');
    }
    // 合言葉を変えたら、また聞く
    if (mounted) setState(() => _open = saved == BetaGate.password);
  }

  Future<void> _submit() async {
    if (_input.text.trim() != BetaGate.password) {
      setState(() => _wrong = true);
      return;
    }
    setState(() => _open = true);
    try {
      await (await SharedPreferences.getInstance()).setString(
        _key,
        BetaGate.password,
      );
    } catch (e) {
      debugPrint('beta gate save error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_open == true) return widget.child;
    // キーボードが出ても、絵は画面の下まで描いたままにして、欄だけを持ち上げる
    return DecoratedBox(
      decoration: const BoxDecoration(
        image: DecorationImage(
          image: AssetImage(HomePage.garden),
          fit: BoxFit.cover,
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: _open == null
            ? null
            : SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: _card(),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _card() => Container(
    constraints: const BoxConstraints(maxWidth: 360),
    padding: const EdgeInsets.all(18),
    decoration: descriptionCard(),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'β版アクセスパスワード',
          style: TextStyle(
            color: AppColors.raspberry,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text('ただいまβ版のため、パスワードを知っている方だけが遊べます。', style: sheetHint),
        const SizedBox(height: 12),
        TextField(
          controller: _input,
          autocorrect: false,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          decoration: sheetField('パスワード'),
        ),
        if (_wrong) ...[
          const SizedBox(height: 8),
          Text(
            'パスワードが違います。',
            style: TextStyle(color: AppColors.danger, fontSize: 12.5),
          ),
        ],
        const SizedBox(height: 12),
        BattlePillButton(label: '入る', style: 'primary', onTap: _submit),
      ],
    ),
  );
}
