import 'package:flutter/material.dart';

import '../api/adventure_api.dart';
import '../api/api_client.dart';
import '../theme/app_theme.dart';

/// メニューの「緊急停止」の窓。確かめてから [stop] で止めて、打ち切ったものを同じ窓で見せる。
/// [battle] はバトルの画面で押したか（画面に出ている戦闘も終わることを、先に知らせる）。
/// 「停止する」を押したら true（止まったか分からないときも、冒険とバトルの画面を作り直せるように）。
Future<bool> showEmergencyStop(
  BuildContext context, {
  required bool battle,
  required Future<EmergencyStopOutcome> Function() stop,
}) async {
  var pressed = false;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _EmergencyStopDialog(
      battle: battle,
      stop: () {
        pressed = true;
        return stop();
      },
    ),
  );
  return pressed;
}

class _EmergencyStopDialog extends StatefulWidget {
  const _EmergencyStopDialog({required this.battle, required this.stop});

  final bool battle;
  final Future<EmergencyStopOutcome> Function() stop;

  @override
  State<_EmergencyStopDialog> createState() => _EmergencyStopDialogState();
}

class _EmergencyStopDialogState extends State<_EmergencyStopDialog> {
  /// 返事を待っているか。待っているあいだは、窓を閉じられない。
  bool _busy = false;
  EmergencyStopOutcome? _outcome;
  String? _error;

  Future<void> _stop() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    EmergencyStopOutcome? outcome;
    String? error;
    try {
      outcome = await widget.stop();
    } catch (e) {
      debugPrint('emergency stop error: $e');
      error = e is ApiException ? e.message : '理由が分かりませんでした。';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _outcome = outcome;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final outcome = _outcome;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(switch (outcome) {
          _ when _busy => '停止しています…',
          null when _error != null => '緊急停止できませんでした',
          null => '緊急停止しますか？',
          _ => '緊急停止しました',
        }),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: switch (outcome) {
              _ when _busy => const [
                Center(child: CircularProgressIndicator()),
              ],
              null when _error != null => [
                Text(_error!, style: TextStyle(color: AppColors.danger)),
              ],
              null => _about(),
              final done => _result(done),
            },
          ),
        ),
        actions: [
          if (!_busy)
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(outcome == null && _error == null ? 'やめる' : '閉じる'),
            ),
          if (!_busy && outcome == null)
            TextButton(
              onPressed: _stop,
              style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              child: Text(_error == null ? '停止する' : 'もう一度'),
            ),
        ],
      ),
    );
  }

  /// 止める前の説明：打ち切るものと、残るもの。
  List<Widget> _about() => [
    const Text('不具合などで冒険や戦闘が進まなくなったときに、途中のものを打ち切ります。通常のルールの操作ではありません。'),
    const _Heading('打ち切るもの'),
    _Line(
      widget.battle
          ? 'この画面に出ている戦闘と探索（ほかの方の戦闘でも終わります）'
          : '参加している戦闘と探索（いっしょにいる方の戦闘も終わります）',
    ),
    const _Line('途中の進行ロール（最後の戦闘を止めたときも、次は1回目から振ります）'),
    const _Line('途中の宣言と、パーティーへの参加'),
    const _Heading('残るもの'),
    const _Line('今のHPなどの値と状態（《戦闘不能》も残ります）、所持品、所持金、現在地'),
    const _Line('終えた進行ロールと、まだ記録していない入手'),
    const SizedBox(height: 10),
    Text(
      'バトルの画面で始めた試しの戦闘は、HPや所持品を戦闘前に戻します。',
      style: TextStyle(color: AppColors.inkSoft, fontSize: 12.5, height: 1.5),
    ),
  ];

  /// 止めた結果：打ち切ったものと、行えなかったこと。
  List<Widget> _result(EmergencyStopOutcome outcome) => [
    if (outcome.done.isEmpty && outcome.problems.isEmpty)
      const Text('途中のものは、ありませんでした。'),
    for (final line in outcome.done) _Line(line),
    if (outcome.problems.isNotEmpty) ...[
      _Heading('確かめてください', color: AppColors.danger),
      for (final line in outcome.problems) _Line(line, color: AppColors.danger),
    ],
    const SizedBox(height: 10),
    Text(
      '閉じると、冒険とバトルの画面を読み直します。',
      style: TextStyle(color: AppColors.inkSoft, fontSize: 12.5, height: 1.5),
    ),
  ];
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, {this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 2),
    child: Text(
      text,
      style: TextStyle(
        color: color ?? AppColors.raspberry,
        fontSize: 13,
        fontWeight: FontWeight.bold,
      ),
    ),
  );
}

/// 点を付けた1項目。
class _Line extends StatelessWidget {
  const _Line(this.text, {this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      color: color ?? AppColors.ink,
      fontSize: 13,
      height: 1.5,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('・', style: style),
          Expanded(child: Text(text, style: style)),
        ],
      ),
    );
  }
}
