import 'dart:async';

import 'package:flutter/material.dart';

import '../../api/adventure_api.dart';
import '../../models/battle_status.dart';
import '../../utils/discord_text.dart';

/// 手元で集める入力（対象・目標値・使用方法・宣言の確認など）を、Bot の案内と同じ操作の窓で出すための案内。
/// 窓で押したもの（?s 番号・?y・?n）を [reply] で返す。窓を閉じたら null（サーバーには何も送らない）。
/// 選択肢の値は窓の中では番号（1から）にし、押されたら元の値に戻す（名前に空白があっても選べるように）。
class LocalPrompt {
  LocalPrompt({
    required String text,
    String title = '',
    String kind = 'choice',
    List<AdventureNeedChoice> choices = const [],
    int max = 1,
    bool typed = false,
    String input = '',
    String detail = '',
    bool area = false,
    String countLabel = '',
    String countUnit = '回',
    String countNote = '',
    int count = 1,
    int maxCount = 1,
    List<BattlePromptButton> buttons = const [],
    List<UnavailableSkill> unavailable = const [],
  }) : values = [for (final c in choices) c.value],
       labels = [for (final c in choices) c.label],
       prompt = BattlePrompt(
         text: appText(text),
         title: title,
         kind: kind,
         choices: [
           for (final (i, c) in choices.indexed)
             BattleChoice(
               value: '${i + 1}',
               // 番号を入力してもらう案内（同じ対象を重ねて選ぶ）は、番号も見せる
               label: typed ? '${i + 1}：${c.label}' : c.label,
             ),
         ],
         maxSelections: max < 1 ? 1 : max,
         typed: typed,
         input: input,
         detail: detail,
         area: area,
         countLabel: countLabel,
         countUnit: countUnit,
         countNote: countNote,
         count: count,
         maxCount: maxCount,
         buttons: buttons,
         unavailable: unavailable,
         forMe: true,
       );

  /// 窓に出す案内。
  final BattlePrompt prompt;

  /// 選択肢の元の値と名前（番号の順）。
  final List<String> values;
  final List<String> labels;

  final _reply = Completer<String?>();

  /// 窓で押したもの（?s 番号・?y・?n など）。窓を閉じたら null。
  Future<String?> get reply => _reply.future;

  /// もう答えを受け取ったか（窓を閉じたときも含む）。
  bool get answered => _reply.isCompleted;

  /// 窓で押したものを受け取る（2回目からは無視する）。
  void answer(String? command) {
    if (!_reply.isCompleted) _reply.complete(command);
  }

  /// ?s の答えを、元の値（選択肢）か、書いた文字（数量・名前）にする。読めなければ null。
  AdventureAnswer? read(String command) {
    if (!command.startsWith('?s ')) return null;
    final rest = command.substring(3).trim();
    if (rest.isEmpty) return null;
    if (values.isEmpty) return AdventureAnswer([rest]);
    final picked = <String>[];
    for (final token in rest.split(RegExp(r'\s+'))) {
      final n = int.tryParse(token);
      if (n == null || n < 1 || n > values.length) {
        picked.clear();
        break;
      }
      picked.add(values[n - 1]);
    }
    if (picked.isNotEmpty) return AdventureAnswer(picked);
    // 選択肢に無い文字は、名前で指定したもの（調べる物・場所）
    return prompt.input == 'text'
        ? AdventureAnswer(const [], text: rest)
        : null;
  }

  /// 選んだものの名前（宣言の確認に添える）。
  String describe(AdventureAnswer answer) =>
      answer.text ??
      [
        for (final v in answer.values)
          labels.elementAtOrNull(values.indexOf(v)) ?? v,
      ].join('、');
}

/// 窓で選んだ回数（「?count 3」）。違えば null。
int? readPromptCount(String? reply) =>
    reply != null && reply.startsWith('?count ')
    ? int.tryParse(reply.substring('?count '.length))
    : null;

/// 取消のボタン（押すと ?n）。
const cancelButton = BattlePromptButton(
  label: '取消',
  command: '?n',
  style: 'danger',
);

/// 読むだけの窓の「閉じる」（押すと ?n）。
const closeButton = BattlePromptButton(
  label: '閉じる',
  command: '?n',
  style: 'secondary',
);

/// 操作の窓（BattlePromptSheet）を出す画面に共通の、窓の開け閉めと手元の案内の受け渡し（バトル・冒険の画面）。
/// 窓は1つだけで、案内が変わっても開いたまま中身を替える。人が窓を閉じたら手元の案内はやめる（何も送らない）。
/// アプリが閉じたあと（実行処理で演出を見せるときなど）に次の手元の案内が来ていたら、閉じ終わってから開き直す。
mixin PromptSheetHost<T extends StatefulWidget> on State<T> {
  /// 操作の窓が開いているか（閉じかけを含む）。
  bool sheetOpen = false;
  BuildContext? _sheetContext;

  /// アプリが窓を閉じたか（閉じたのが人なら、手元の案内をやめる）。
  bool _closedByApp = false;

  /// いま窓に出している手元の案内（宣言の入力など）。無ければ Bot の案内などを出す。
  LocalPrompt? localPrompt;

  /// 窓を開く（画面ごとの中身で。中で [showPromptSheet] を呼ぶ）。
  void openPromptSheet();

  /// 開いている窓の中身を、今の案内に替える。
  void refreshPromptSheet();

  /// 窓を出す。[builder] が窓の中身。
  void showPromptSheet(WidgetBuilder builder) {
    sheetOpen = true;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        _sheetContext = sheetContext;
        return builder(sheetContext);
      },
    ).whenComplete(_sheetClosed);
  }

  void _sheetClosed() {
    sheetOpen = false;
    _sheetContext = null;
    final byApp = _closedByApp;
    _closedByApp = false;
    final local = localPrompt;
    if (local == null || local.answered) return;
    if (byApp) {
      // 閉じているあいだに次の手元の案内が来たら、開き直す
      if (mounted) openPromptSheet();
    } else {
      // 人が窓を閉じたら、手元の案内をやめる（サーバーには何も送らない）
      local.answer(null);
    }
  }

  /// 開いている窓を閉じる。
  void closePromptSheet() {
    final sheet = _sheetContext;
    _sheetContext = null;
    if (sheet != null && sheet.mounted) {
      _closedByApp = true;
      Navigator.of(sheet).pop();
    }
  }

  /// 手元の案内を窓に出して、押したものを待つ。窓が開いていれば中身だけ替える。
  Future<String?> askLocal(LocalPrompt local) {
    localPrompt?.answer(null);
    localPrompt = local;
    if (sheetOpen) {
      refreshPromptSheet();
    } else {
      openPromptSheet();
    }
    return local.reply;
  }

  /// 手元の案内を終える（待っていれば null を返す）。
  void endLocalPrompt() {
    localPrompt?.answer(null);
    localPrompt = null;
  }

  /// 窓で押したものを、手元の案内に渡す。手元の案内が無ければ false（Bot の案内への操作）。
  /// 宣言・実行処理（?y）は、窓を閉じて結果や演出を見せる。
  bool answerLocal(String command) {
    final local = localPrompt;
    if (local == null) return false;
    local.answer(command);
    if (command == '?y') closePromptSheet();
    return true;
  }
}
