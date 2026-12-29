import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../theme/app_theme.dart';
import '../garden_popup.dart';
import '../data/data_card.dart';
import '../pill_input_bar.dart';
import 'battle_controls.dart';
import 'battle_count_stepper.dart';

/// 操作の窓（ポップアップ）。Bot が今求めている案内（スキルの宣言・実行処理など）を、
/// 文章と選択肢・ボタンで出す。押したコマンドを返す。戦場の上に重ねるので、戦場の並びは動かない。
/// 処理中の印は窓の中に出さず、戦場の上の帯に出す（窓の高さが処理のたびに変わらないように）。
class BattlePromptSheet extends StatefulWidget {
  const BattlePromptSheet({
    super.key,
    required this.prompt,
    required this.title,
    required this.onAnswer,
    required this.onSendText,
    this.busy = false,
    this.onEmergencyClose,
    this.onSurrender,
    this.readOnly = false,
  });

  /// 出す案内（文章・選択肢・ボタン・番号入力の要否）。
  final BattlePrompt prompt;

  /// 窓の見出し（案内の種類の見出し、戦闘の結果、操作など）。
  final String title;

  /// 操作を送った後の処理中。選択肢・ボタン・入力欄を押せなくして薄く見せる（印は戦場の上の帯に出す）。
  final bool busy;

  /// 選択肢やボタンを押したとき、そのコマンド（?y・?n・?s 番号 など）を渡す。
  final ValueChanged<String> onAnswer;

  /// 番号の入力欄から送る文字（?s 番号 など）。
  final ValueChanged<String> onSendText;

  /// 緊急停止。窓の見出しの横に出す。無いときは出さない。処理中でも押せる。
  final VoidCallback? onEmergencyClose;

  /// 降参。緊急停止の横に出す。無いとき（代表者でないとき）は出さない。処理中は押せない。
  final VoidCallback? onSurrender;

  /// ほかの人宛ての案内か。見るだけで、選択肢・ボタン・入力欄は押せない。
  final bool readOnly;

  @override
  State<BattlePromptSheet> createState() => _BattlePromptSheetState();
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

  /// 出すボタン。入力だけを求める案内（目星の目標値など）にボタンが無ければ、止まらないように「取消」（?n）を出す。
  List<BattlePromptButton> get _buttons {
    final prompt = widget.prompt;
    if (prompt.buttons.isNotEmpty || !prompt.asksInput) return prompt.buttons;
    return const [
      BattlePromptButton(label: '取消', command: '?n', style: 'danger'),
    ];
  }

  /// 宣言の確認の文章を、スキルの詳細と同じ囲み（装飾した書き方）で出すか。詳細が別にあれば、そちらを囲みで出す。
  bool get _declarationCard {
    final prompt = widget.prompt;
    return prompt.kind == 'declaration' &&
        prompt.detail.isEmpty &&
        prompt.text.isNotEmpty;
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
    return GardenPopup(
      docked: true,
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
                        color: AppColors.raspberryLight,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  // 見出しと緊急停止は同じ行に置く（緊急停止は常に出すので、窓の高さは変わらない）。
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.title,
                          style: TextStyle(
                            color: AppColors.raspberry,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (widget.onSurrender != null)
                        BattleSurrender(onTap: widget.busy ? null : widget.onSurrender),
                      if (widget.onEmergencyClose != null)
                        BattleEmergencyClose(onTap: widget.onEmergencyClose!),
                    ],
                  ),
                  // スキルの詳細は、データ検索と同じ囲みで出す（案内の文章より上）。
                  if (prompt.detail.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    // 読むだけの窓（納品できないクエスト）は、選択肢が無いぶん広く見せる
                    DataCard(text: prompt.detail, maxHeight: prompt.kind == 'blocked' ? size.height * 0.55 : textMax),
                  ],
                  // 宣言の確認（スキルと処理予定）は、詳細が別に無ければ、文章をスキルの詳細と同じ囲みで出す。
                  if (_declarationCard) ...[
                    const SizedBox(height: 8),
                    DataCard(text: prompt.text, maxHeight: textMax),
                  ],
                  if (prompt.text.isNotEmpty && !_declarationCard) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.cream.withValues(
                          alpha: AppColors.descriptionOpacity,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: textMax),
                        child: SingleChildScrollView(
                          child: Text(
                            prompt.text,
                            style: TextStyle(
                              color: AppColors.ink,
                              fontSize: 13,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  // ほかの人宛ての案内は見るだけにする（押せない）。
                  if (widget.readOnly) ...[
                    const SizedBox(height: 10),
                    Text(
                      'ほかの人宛ての案内です。見るだけできます。',
                      style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
                    ),
                  ],
                  // 選べる数が多いとき（購入・交換）は、増減と入力で決める（数え直しているあいだも、続けて変えられる）。
                  if (prompt.maxCount > BattleCountPanel.listLimit) ...[
                    const SizedBox(height: 10),
                    BattleCountStepper(
                      prompt: prompt,
                      buttons: _buttons,
                      busy: widget.busy || widget.readOnly,
                      onSend: widget.onAnswer,
                    ),
                  ] else
                  // 処理中・見るだけの案内は、選択肢・ボタン・入力欄を押せないようにする（見た目も薄くする）。
                  IgnorePointer(
                    ignoring: widget.busy || widget.readOnly,
                    child: Opacity(
                      opacity: widget.busy || widget.readOnly ? 0.4 : 1,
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
                          // 続けて宣言する回数（採取・製作）は、何の宣言かを見ながら、同じ窓で選ぶ。
                          if (prompt.maxCount > 1) ...[
                            const SizedBox(height: 10),
                            BattleCountPanel(
                              label: prompt.countLabel,
                              unit: prompt.countUnit,
                              count: prompt.count,
                              maxCount: prompt.maxCount,
                              onSend: widget.onAnswer,
                            ),
                          ],
                          if (_buttons.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            BattleButtonRow(
                              buttons: _buttons,
                              onSend: widget.onAnswer,
                            ),
                          ],
                          // 入力欄は、番号・数値・名前を入力してもらう案内のときだけ出す。
                          if (prompt.asksInput) ...[
                            const SizedBox(height: 10),
                            PillInputBar(
                              controller: _textCtrl,
                              focusNode: _focusNode,
                              hintText: prompt.inputHint,
                              keyboardType: prompt.input == 'number' ? const TextInputType.numberWithOptions(decimal: true) : null,
                              buttonIcon: Icons.north_east_rounded,
                              textInputAction: TextInputAction.send,
                              onSubmit: _submitText,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
