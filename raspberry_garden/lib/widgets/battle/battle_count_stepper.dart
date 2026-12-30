import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/battle_status.dart';
import '../../theme/app_theme.dart';
import 'battle_controls.dart';

/// 選べる数が多いとき（購入・交換）に、宣言の確認の窓の中で数を決める欄と、その下のボタン。
/// 増減のボタンか数字の入力で決め、手が止まったら [onSend] に「?count 数」を渡す（続けて押しても、1回だけ数え直す）。
/// 窓の文章（今持っている数と予定の数）が選んだ数のものになるまで、宣言のボタンは押せない。
class BattleCountStepper extends StatefulWidget {
  const BattleCountStepper({
    super.key,
    required this.prompt,
    required this.buttons,
    required this.onSend,
    this.busy = false,
  });

  /// 出している案内。[BattlePrompt.count] が、窓の文章の数。
  final BattlePrompt prompt;
  final List<BattlePromptButton> buttons;
  final ValueChanged<String> onSend;

  /// 送った数で数え直しているあいだ。数は続けて変えられる。
  final bool busy;

  @override
  State<BattleCountStepper> createState() => _BattleCountStepperState();
}

class _BattleCountStepperState extends State<BattleCountStepper> {
  /// 手が止まったと見なすまでの時間。入力は、2桁目を待つので長めにする。
  static const _tapWait = Duration(milliseconds: 350);
  static const _typeWait = Duration(milliseconds: 800);

  late int _value = widget.prompt.count;
  late final _text = TextEditingController(text: '$_value');
  final _focus = FocusNode();
  Timer? _timer;

  /// 送って、返事を待っている数。
  int? _sent;

  int get _max => widget.prompt.maxCount;

  /// 入力欄の数字が、選べる数か（消した直後などは違う）。
  bool get _valid => int.tryParse(_text.text) == _value;

  /// 窓の文章が、今選んでいる数のものか。
  bool get _settled =>
      !widget.busy &&
      _timer == null &&
      _sent == null &&
      _valid &&
      _value == widget.prompt.count;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(BattleCountStepper old) {
    super.didUpdateWidget(old);
    if (identical(old.prompt, widget.prompt)) {
      // ほかの処理を待っていたなら、終わってから送る
      if (old.busy && !widget.busy && _timer == null && _sent == null) {
        _timer = Timer(Duration.zero, _send);
      }
      return;
    }
    // 返事が来た。待つあいだに数を変えていなければ、文章の数（選べなければ前の数）に合わせる
    final sent = _sent;
    _sent = null;
    if (_timer != null) return;
    if (sent == null || _value == sent) {
      _show(widget.prompt.count);
    } else {
      _timer = Timer(Duration.zero, _send);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onFocus() {
    if (_focus.hasFocus) {
      _text.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _text.text.length,
      );
    } else if (!_valid) {
      // 空のまま入力をやめたら、元の数に戻す
      setState(() => _show(_value));
    }
  }

  void _show(int value) {
    _value = value;
    if (_text.text != '$value') _text.text = '$value';
  }

  void _step(int by) {
    setState(() => _show((_value + by).clamp(1, _max)));
    _later(_tapWait);
  }

  void _typed(String text) {
    final n = int.tryParse(text);
    setState(() {
      if (n != null && n >= 1 && n <= _max) _value = n;
    });
    _later(_typeWait);
  }

  void _later(Duration wait) {
    _timer?.cancel();
    _timer = Timer(wait, _send);
  }

  void _send() {
    _timer?.cancel();
    _timer = null;
    if (!mounted) return;
    setState(() {
      // 前に送った数の返事を待っているあいだは、返事が来てから送る
      if (_sent != null || widget.busy || _value == widget.prompt.count) return;
      _sent = _value;
    });
    if (_sent == _value) widget.onSend('?count $_value');
  }

  @override
  Widget build(BuildContext context) {
    final settled = _settled;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: glassCard(radius: 16, opacity: 0.54),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${widget.prompt.countLabel}（1〜$_max）',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _stepButton('−10', '10減らす', -10),
                  _stepButton('−1', '1減らす', -1),
                  _numberField(),
                  _stepButton('+1', '1増やす', 1),
                  _stepButton('+10', '10増やす', 10),
                ],
              ),
              if (widget.prompt.countNote.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  widget.prompt.countNote,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.danger,
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        BattleButtonRow(
          buttons: widget.buttons,
          // 数を変えた直後（薄くなる前）に押されても、宣言しない
          onSend: (command) {
            if (command != '?y' || _settled) widget.onSend(command);
          },
          enabled: (b) => b.command == '?y' ? settled : !widget.busy,
        ),
      ],
    );
  }

  Widget _stepButton(String label, String tip, int by) {
    final enabled = by < 0 ? _value > 1 : _value < _max;
    return Flexible(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Tooltip(
          message: tip,
          child: BattlePillButton(
            label: label,
            style: 'secondary',
            compact: true,
            onTap: enabled ? () => _step(by) : null,
          ),
        ),
      ),
    );
  }

  Widget _numberField() => SizedBox(
    width: 84,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: TextField(
        controller: _text,
        focusNode: _focus,
        textAlign: TextAlign.center,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter('$_max'.length),
        ],
        style: TextStyle(
          color: AppColors.raspberry,
          fontSize: 17,
          fontWeight: FontWeight.bold,
        ),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: Colors.white,
          suffixText: widget.prompt.countUnit,
          suffixStyle: TextStyle(color: AppColors.inkSoft, fontSize: 12),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 9,
          ),
          enabledBorder: _border(AppColors.blush),
          focusedBorder: _border(AppColors.raspberry),
        ),
        onChanged: _typed,
        onSubmitted: (_) {
          if (!_valid) setState(() => _show(_value));
          _send();
        },
      ),
    ),
  );

  static OutlineInputBorder _border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: color, width: 1.5),
  );
}
