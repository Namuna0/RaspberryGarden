import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../theme/app_theme.dart';
import '../pill_input_bar.dart';
import 'battle_controls.dart';

/// 操作の窓（ポップアップ）。Bot が今求めている案内（宣言・対象選択・その他の処理・実行処理など）を、
/// 文章と選択肢・ボタンで出す。押したコマンドを返す。戦場の上に重ねるので、戦場の並びは動かない。
class BattlePromptSheet extends StatefulWidget {
  const BattlePromptSheet({
    super.key,
    required this.prompt,
    required this.title,
    required this.onAnswer,
    required this.onSendText,
    this.busy = false,
  });

  /// 出す案内（文章・選択肢・ボタン・番号入力の要否）。
  final BattlePrompt prompt;

  /// 窓の見出し（案内の種類の見出し、戦闘の結果、操作など）。
  final String title;

  /// 操作を送った後の処理中。選択肢・ボタン・入力欄を押せなくし、「処理中」と出す（戦闘を終了だけは押せる）。
  final bool busy;

  /// 選択肢やボタンを押したとき、そのコマンド（?y・?n・?s 番号 など）を渡す。
  final ValueChanged<String> onAnswer;

  /// 番号の入力欄から送る文字（?s 番号 など）。
  final ValueChanged<String> onSendText;

  @override
  State<BattlePromptSheet> createState() => _BattlePromptSheetState();
}

/// 「処理中」の印。送った操作の結果を Bot が返すまで出す。
class _ProcessingBanner extends StatelessWidget {
  const _ProcessingBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.blush.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Row(
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.raspberry,
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              '処理中です…（終わるまで操作はできません）',
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BattlePromptSheetState extends State<BattlePromptSheet> {
  final _textCtrl = TextEditingController();
  final _focusNode = FocusNode();

  @override
  void dispose() {
    _textCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _submitText() {
    final text = _textCtrl.text.trim();
    if (text.isEmpty) return;
    _textCtrl.clear();
    widget.onSendText(text);
  }

  @override
  Widget build(BuildContext context) {
    final prompt = widget.prompt;
    final size = MediaQuery.sizeOf(context);
    final textMax = size.height * 0.4;
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            12,
            18,
            14 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          // 選択肢が多いときは窓の中でスクロールする（窓の外には広げない）。
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: size.height * 0.85),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.blush,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    widget.title,
                    style: const TextStyle(
                      color: AppColors.raspberry,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (prompt.text.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.blush.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: textMax),
                        child: SingleChildScrollView(
                          child: Text(
                            prompt.text,
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontSize: 13,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (widget.busy) ...[
                    const SizedBox(height: 10),
                    const _ProcessingBanner(),
                  ],
                  // 処理中は選択肢・ボタン・入力欄を押せないようにする（見た目も薄くする）。
                  IgnorePointer(
                    ignoring: widget.busy,
                    child: Opacity(
                      opacity: widget.busy ? 0.4 : 1,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (prompt.choices.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            BattleChoicePanel(
                              // 選択肢が変わったら、選びかけの状態を捨てる。
                              key: ValueKey(prompt.key),
                              choices: prompt.choices,
                              maxSelections: prompt.maxSelections,
                              onSend: widget.onAnswer,
                            ),
                          ],
                          if (prompt.buttons.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            BattleButtonRow(
                              buttons: prompt.buttons,
                              onSend: widget.onAnswer,
                            ),
                          ],
                          // 入力欄は、番号を入力してもらう案内のときだけ出す。
                          if (prompt.typed) ...[
                            const SizedBox(height: 10),
                            PillInputBar(
                              controller: _textCtrl,
                              focusNode: _focusNode,
                              hintText: '番号を入力（複数は空白で区切る）',
                              buttonIcon: Icons.north_east_rounded,
                              textInputAction: TextInputAction.send,
                              onSubmit: _submitText,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  // 処理中でも、戦闘を終了だけは押せる（確認は画面側で出す）。
                  if (widget.busy) ...[
                    const SizedBox(height: 12),
                    BattlePillButton(
                      label: '戦闘を終了',
                      style: 'danger',
                      onTap: () => widget.onAnswer('?battle close'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
