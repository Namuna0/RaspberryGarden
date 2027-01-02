import 'dart:async';

import 'package:flutter/material.dart';

import '../api/adventure_api.dart';
import '../api/api_client.dart';
import '../models/adventure_status.dart';
import '../models/battle_status.dart';
import '../models/pending_gain.dart';
import '../navigation/garden_passage.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/garden_popup.dart';
import '../widgets/adventure/adventure_log_panel.dart';
import '../widgets/adventure/area_parts.dart';
import '../widgets/adventure/fallen_card.dart';
import '../widgets/adventure/food_set_sheet.dart';
import '../widgets/adventure/log_slide_page.dart';
import '../widgets/adventure/sale_sheet.dart';
import '../widgets/battle/battle_controls.dart';
import 'battle_page.dart';
import '../widgets/battle/battle_prompt_sheet.dart';
import '../widgets/battle/gain_filing.dart';
import '../widgets/battle/local_prompt.dart';
import '../widgets/character/character_login_form.dart';
import '../widgets/creation/creation_parts.dart';
import '../widgets/data/data_card.dart';
import '../widgets/area_mini_map.dart';
import '../models/area_map.dart';
import '../widgets/page_header.dart';
import '../widgets/wallpaper_label.dart';

/// 冒険の画面。今いるエリアの絵と説明・施設を見せ、戦闘の外でできること（宿泊・お買い物・進行・採取・スキルなど）を宣言する。
/// ゲームの処理はサーバー（Bot）だけで済み、Discord は結果を流す先の1つ（ログはそれを読んで見せるだけ）。
/// 宣言できることと、宣言に要る入力（対象・料理・目標値など）は、チャンネルに何も出さずに読み（/api/adventure/choices）、施設の下に並べておく。
/// ボタンを押したら、入力と宣言の確認は Bot の案内と同じ窓で手元で済ませ（取消はサーバーに送らない）、1回で宣言する（/api/adventure/declare）。
/// 宣言を終えたら、結果（判定の成否・入手と、データベースに記録した内容）を窓で見せる（ログにも出る）。レシピなど1回で宣言できないものだけ、?dec 行動名 で Bot の案内に答えながら宣言する。
class AdventurePage extends StatefulWidget {
  const AdventurePage({
    super.key,
    required this.session,
    this.active = true,
    this.onOpenMenu,
  });

  final AppSession session;

  /// 表示されているか（IndexedStack で隠れている間は読み直さず、窓も開かない）。
  final bool active;

  /// 見出しのメニューボタンで、横のメニューを開く。
  final VoidCallback? onOpenMenu;

  @override
  State<AdventurePage> createState() => _AdventurePageState();
}

/// 窓に出す案内と、処理中か。
class _SheetShown {
  const _SheetShown(this.prompt, {this.busy = false});

  final BattlePrompt prompt;
  final bool busy;
}

class _AdventurePageState extends State<AdventurePage>
    with SingleTickerProviderStateMixin, PromptSheetHost, GainFiling {
  static const _interval = Duration(seconds: 2);

  /// 操作を送った直後と、少し後にもう一度読む（Bot の返事が遅れるため）。
  static const _afterSendDelay = Duration(milliseconds: 250);
  static const _settleDelay = Duration(milliseconds: 1500);

  /// 操作を送ったあと、Bot の返事（案内の変化）を待つ上限。
  static const _answerWait = Duration(seconds: 8);

  static final _epoch = DateTime.fromMillisecondsSinceEpoch(0);

  Timer? _timer;
  bool _refreshing = false;

  /// 行き先への移動を送っているあいだ（二重に送らない）。

  /// ログの画面を出しているか。
  bool _logMode = false;

  /// 共通商店を開いているか（品が多いので、ふだんは畳んでおく）。
  bool _shopOpen = false;

  AdventureStatus? _status;
  String? _error;
  bool _needsLogin = false;

  bool _sending = false;
  String? _answeredKey;
  DateTime _answeredAt = _epoch;

  /// 施設のボタンからの宣言を進めているあいだ。
  bool _declaring = false;

  /// 今宣言できること（チャンネルに出さずに読んだもの）。まだ読んでいなければ null。
  AdventureChoices? _choices;

  /// 宣言できることを読んだときのエリア（移ったら読み直す）。
  String? _choicesArea;

  /// 宣言できることを読めなかった時刻とエリア（読めていれば null）。
  (DateTime, String)? _choicesFailed;

  /// 宣言できることを読めなかった理由（利用者に見せてよい文章。分からなければ空）。
  String _choicesError = '';

  /// 読めなかったとき、自動で読み直すまでの間（数秒ごとの更新のたびに読み直すと、表示がちらつく）。
  static const _choicesRetry = Duration(seconds: 30);

  /// 読めなかったばかりなので、自動の読み直しを待つか。
  bool _choicesResting(String area) =>
      _choicesFailed != null &&
      _choicesFailed!.$2 == area &&
      DateTime.now().difference(_choicesFailed!.$1) < _choicesRetry;

  /// 宣言できることを読んでいるあいだ。
  bool _loadingChoices = false;

  /// 最後に宣言した採取（「続けて採取する」で、同じ採取をもう一度宣言する）。
  String? _repeatGather;

  /// 「続けて採取する」で送ったとき、次に届く宣言の確認（?y）を窓を開かずに送る。
  bool _autoConfirm = false;

  /// 最後に宣言した行動（結果の窓に「続けて採取する」を出すかを決める）。
  String? _lastDeclared;

  /// 宣言の入力や確認の窓で「取消」を押したか（スキルなどの一覧から選んでいれば、一覧に戻る）。
  bool _cancelled = false;

  bool _resultSeeded = false;

  /// 結果の窓を出しているあいだ。
  bool _showingResult = false;

  /// もう記録先を聞いた記録待ちの入手（同じ顔ぶれのあいだは、自動では聞き直さない。「入手を記録する」からは開ける）。
  String _askedGains = '';

  String? _shownKey;

  /// この画面の中で戦闘を出しているか（冒険の宣言から始まった戦闘。バトルの画面には移らない）。
  bool _inBattle = false;

  /// 戦闘の画面へ入れ替わる途中で、まだ帳に隠れきっていないか。
  bool _entering = false;

  /// 遭遇せずに終わった進行ロール（戦闘の画面の中で、1回ずつ見せて結果を出す）。
  BattleRun? _run;

  /// 戦闘の画面から戻ったところか。結果と記録は戦闘の画面の中で見せてあるので、もう窓では出さない。
  bool _backFromBattle = false;

  /// 町と戦闘を入れ替えるときの演出。
  late final GardenPassage _passage = GardenPassage(this);

  /// 隠れている画面と、演出を減らす設定では、すぐに入れ替える。
  bool get _still => !widget.active || MediaQuery.disableAnimationsOf(context);

  /// この画面の中で戦闘を出す（レースの帳で包んで、戦場に入れ替える）。
  /// [show] は、冒険の画面に出す中身の切り替え（帳に隠れてから行う。先に替えると、閉じる前に画面が動いて見える）。
  void _openBattle([VoidCallback? show]) {
    if (_inBattle || _passage.running) return;
    closePromptSheet();
    _entering = true;
    final ready = _battleReady = Completer<void>();
    unawaited(
      _pass(() {
        _entering = false;
        if (!mounted) return;
        show?.call();
        setState(() => _inBattle = true);
      }, ready.future, PassageKind.battle),
    );
  }

  /// 入れ替えの演出を見せる。演出のあいだに届いた案内や入手の窓は、終わってから出す（演出に重ねない）。
  Future<void> _pass(
    VoidCallback turn,
    Future<void> ready,
    PassageKind kind,
  ) async {
    await _passage.run(turn, ready: ready, still: _still, kind: kind);
    if (mounted && !_inBattle) _offerNews();
  }

  /// 届いている案内・宣言の結果・記録待ちの入手の窓を出す。
  void _offerNews() {
    if (_passage.running) return;
    _syncPrompt();
    // 案内に答えながら宣言したとき（レシピなど）の結果は、ここで届く
    unawaited(_showNewResult().then((_) => _askNewGains()));
  }

  /// 戦闘の画面が、戦況を読み終えたら完了する。
  Completer<void>? _battleReady;

  void _onBattleReady() {
    final ready = _battleReady;
    if (ready != null && !ready.isCompleted) ready.complete();
  }

  /// 戦闘が終わったら（結果を見せ終えたら）、冒険の画面に戻して読み直す。
  void _leaveBattle() {
    if (!_inBattle || !mounted) return;
    final ready = Completer<void>();
    void turn() {
      if (!mounted) return;
      setState(() {
        _inBattle = false;
        _run = null;
      });
      _shownKey = null;
      _backFromBattle = true;
      _refresh(fresh: true).whenComplete(ready.complete).then((_) => _loadChoices());
    }

    // 入れ替えの途中なら、演出は重ねない
    if (_passage.running) {
      turn();
      return;
    }
    unawaited(_pass(turn, ready.future, PassageKind.home));
  }

  final ValueNotifier<_SheetShown?> _sheet = ValueNotifier<_SheetShown?>(null);

  /// エリアの画面のスクロール（エリアを移ったら、一番上に戻す）。
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    if (widget.active) _refresh();
    // 戦闘を出しているあいだは、戦闘の画面が読み直す（冒険の画面は読まない）
    _timer = Timer.periodic(_interval, (_) {
      if (widget.active && !_inBattle) _refresh();
    });
  }

  @override
  void didUpdateWidget(covariant AdventurePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 表示に切り替わったら読み直す。隠れたら、開いている窓は閉じる（ほかの画面に重ねない）。
    if (widget.active && !oldWidget.active) {
      _shownKey = null;
      _refresh().then((_) => _loadChoices());
    }
    if (!widget.active && oldWidget.active) closePromptSheet();
  }

  @override
  void dispose() {
    _passage.dispose();
    _timer?.cancel();
    _sheet.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// 読み直す。[fresh] なら、読んでいる途中のもの（操作を送る前に読み始めたもの）が終わってから、もう一度読む。
  Future<void> _refresh({bool fresh = false}) async {
    if (_refreshing) {
      if (!fresh) return;
      while (_refreshing && mounted) {
        await Future<void>.delayed(const Duration(milliseconds: 30));
      }
      if (!mounted) return;
    }
    _refreshing = true;
    try {
      final status = await widget.session.adventure.status(
        me: widget.session.userId,
      );
      if (!mounted) return;
      final wasBattle = _status?.battle ?? false;
      final moved =
          _status != null && _status!.area.name != status.area.name;
      final ready = Completer<void>();
      void show() {
        if (!mounted) return;
        // エリアを移ったら、続けての採取は終わり。新しいエリアは一番上（エリアの絵）から見せる
        if (moved) {
          _repeatGather = null;
          _autoConfirm = false;
          if (_scroll.hasClients) _scroll.jumpTo(0);
        }
        // 前回と同じ返事なら、画面を描き直さない（数秒ごとに読み直すため）
        if (!status.sameAs(_status) || _error != null || _needsLogin) {
          setState(() {
            _status = status;
            _error = null;
            _needsLogin = false;
          });
        }
        if (moved) _loadChoices().whenComplete(ready.complete);
      }

      // 戦闘が始まったら（進行で遭遇したときなど）、画面を移らずに、この画面の中で戦闘を出す
      final starts = status.battle && !wasBattle && widget.active && !_inBattle;
      if (starts && !_entering && !_passage.running) _openBattle(show);

      // エリアを移ったときは、ページの切り替えと同じように、魔法陣を見せながら次のエリアに替える
      if (starts) {
        // 中身は、帳に隠れてから替える
      } else if (moved && !status.battle && !_inBattle && !_passage.running) {
        closePromptSheet();
        await _passage.run(
          show,
          ready: ready.future,
          still: _still,
        );
        if (!mounted) return;
      } else {
        show();
      }
      // 画面を開く前からあった結果は、見せない
      if (!_resultSeeded) {
        _resultSeeded = true;
        widget.session.seenResultId = status.result?.id;
      }
      if (_backFromBattle) {
        _backFromBattle = false;
        widget.session.seenResultId = status.result?.id;
        _askedGains = _gainsKey(status.gains);
      }
      if (_answeredKey != null && status.prompt?.key != _answeredKey) {
        _answeredKey = null;
      }
      if (starts) return;
      _offerNews();
      // 初めて読んだとき・エリアを移ったとき・戦闘が終わったときは、宣言できることも読み直す
      if (!status.battle &&
          (_choices == null || _choicesArea != status.area.name || wasBattle) &&
          !_choicesResting(status.area.name)) {
        unawaited(_loadChoices());
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _needsLogin = e.statusCode == 409;
      });
    } catch (e) {
      debugPrint('adventure refresh error: $e');
      if (mounted) setState(() => _error = '通信できませんでした');
    } finally {
      _refreshing = false;
    }
  }

  /// 今宣言できることを読む（チャンネルには何も出さない）。
  Future<void> _loadChoices() async {
    final status = _status;
    if (_loadingChoices ||
        _entering ||
        status == null ||
        status.battle ||
        _needsLogin) {
      return;
    }
    _loadingChoices = true;
    if (mounted) setState(() {});
    try {
      final choices = await widget.session.adventure.choices(
        me: widget.session.userId,
      );
      if (!mounted) return;
      setState(() {
        _choices = choices;
        _choicesArea = status.area.name;
        _choicesFailed = null;
      });
    } catch (e) {
      _choicesFailed = (DateTime.now(), status.area.name);
      _choicesError = e is ApiException ? e.message : '';
      debugPrint('adventure choices error: $e');
    } finally {
      _loadingChoices = false;
      if (mounted) setState(() {});
    }
  }

  /// Bot が1回で宣言できる（宣言に要る入力の情報を送ってくる）か。一覧をまだ読んでいないときは、
  /// 今の Bot は1回で宣言できるので、できるものとする（ほかの方の宣言で止まらないように）。
  bool get _oneShot {
    final choices = _choices;
    return choices == null ||
        choices.choices.isEmpty ||
        choices.choices.any((c) => c.oneShot);
  }

  /// 宣言できること（一覧の名前）を、施設の手段を探す形にする。value も名前（?dec に付けて送る）。
  static List<BattleChoice> _asChoices(AdventureChoices choices) => [
    for (final c in choices.choices)
      BattleChoice(value: c.label, label: c.label),
  ];

  /// 操作を送って返事を待っているあいだ。
  bool get _processing {
    if (_sending) return true;
    final key = _answeredKey;
    return key != null &&
        _status?.prompt?.key == key &&
        DateTime.now().difference(_answeredAt) < _answerWait;
  }

  /// 窓で出す案内（自分宛てで、一覧ではないもの）。
  BattlePrompt? get _sheetPrompt {
    final local = localPrompt;
    if (local != null) return local.prompt;
    final status = _status;
    final prompt = status?.prompt;
    if (status == null || status.battle || prompt == null) return null;
    if (!prompt.forMe || status.hasMenu) return null;
    return prompt;
  }

  /// 宣言の確認・判定などの案内が来たら窓を開く（同じ案内は一度だけ自動で開く）。案内が消えたら閉じる。
  void _syncPrompt() {
    if (!mounted) return;
    final prompt = _sheetPrompt;
    final processing = _processing;
    // 宣言の入力を手元で集めているあいだは、窓を開け閉めせず、処理中の印だけ変える
    if (localPrompt != null) {
      if (sheetOpen && prompt != null) {
        _sheet.value = _SheetShown(prompt, busy: processing);
      }
      return;
    }
    if (sheetOpen) {
      if (prompt == null) {
        if (!processing) closePromptSheet();
        final shown = _sheet.value;
        if (shown != null) {
          _sheet.value = _SheetShown(shown.prompt, busy: processing);
        }
      } else {
        _shownKey = prompt.key;
        _sheet.value = _SheetShown(prompt, busy: processing);
      }
    } else if (prompt != null &&
        !processing &&
        widget.active &&
        _autoConfirm &&
        prompt.key != _shownKey) {
      // 「続けて採取する」：宣言の確認だけは窓を開かずに宣言する。ほかの案内（判定の選択など）は、いつもどおり窓で開く
      _autoConfirm = false;
      if (prompt.kind == 'declaration' &&
          prompt.buttons.any((b) => b.command == '?y')) {
        _shownKey = prompt.key;
        unawaited(_send('?y'));
      } else {
        _shownKey = prompt.key;
        _openSheet();
      }
    } else if (prompt != null &&
        !processing &&
        widget.active &&
        prompt.key != _shownKey) {
      _shownKey = prompt.key;
      _openSheet();
    }
  }

  void _openSheet() {
    final prompt = _sheetPrompt;
    if (sheetOpen || prompt == null) return;
    _sheet.value = _SheetShown(prompt, busy: _processing);
    showPromptSheet(
      (_) => ValueListenableBuilder<_SheetShown?>(
        valueListenable: _sheet,
        builder: (_, shown, _) {
          if (shown == null) return const SizedBox.shrink();
          return BattlePromptSheet(
            key: ValueKey(shown.prompt.key),
            prompt: shown.prompt,
            title: shown.prompt.heading,
            busy: shown.busy,
            onAnswer: _answer,
            onSendText: _answerText,
          );
        },
      ),
    );
  }

  @override
  void openPromptSheet() => _openSheet();

  @override
  void refreshPromptSheet() {
    final prompt = _sheetPrompt;
    if (prompt != null) _sheet.value = _SheetShown(prompt, busy: _processing);
  }

  /// 窓で選んだ操作。宣言（?y）は窓を閉じる（次の案内があれば、また開く）。
  void _answer(String command) {
    if (answerLocal(command)) return;
    if (command == '?y') closePromptSheet();
    _send(command);
  }

  /// 窓の入力欄の文字（?s 番号・目標値・名前など）。
  void _answerText(String text) {
    if (answerLocal('?s $text')) return;
    _send('?s $text');
  }

  /// 手元の案内を終える。窓に Bot の案内が無ければ閉じる。
  void _endLocal() {
    endLocalPrompt();
    if (!mounted) return;
    setState(() {});
    _syncPrompt();
  }

  /// 宣言に要る入力を、Bot の案内と同じ文面で窓に出して答えてもらう。やめたら null。
  /// 何の宣言の入力かが分かるように、宣言するもの（[request]）の名前を文章の上に出す。
  /// 振った判定から選ぶとき（rollPick）は、もう振ってあるので、窓を閉じても聞き直す。
  Future<AdventureAnswer?> _askNeed(
    AdventureNeed need,
    AdventureDeclareRequest request,
  ) async {
    final fixed = need.kind == 'rollMode' || need.kind == 'rollPick';
    while (mounted) {
      final local = LocalPrompt(
        text: [
          request.label,
          if (request.recipe case final recipe?) 'レシピ：$recipe',
          need.title,
        ].join('\n'),
        choices: need.choices,
        max: need.max,
        detail: need.detail,
        input: need.kind == 'number'
            ? 'number'
            : need.freeText
            ? 'text'
            : '',
        buttons: fixed ? const [] : const [cancelButton],
      );
      final reply = await askLocal(local);
      if (reply == null) {
        if (need.kind == 'rollPick') continue;
        return null;
      }
      if (reply == '?n') {
        _cancelled = true;
        return null;
      }
      final answer = local.read(reply);
      if (answer == null) continue;
      if (need.kind == 'number' &&
          num.tryParse(answer.values.firstOrNull ?? '') == null) {
        continue;
      }
      return answer;
    }
    return null;
  }

  /// 選んだ入力を、宣言の確認に添える一行にする。
  static String _pickText(AdventureNeed need, AdventureAnswer answer) {
    final head = switch (need.kind) {
      'number' => '目標値',
      'targets' => '対象',
      'dish' => '〈${need.category}〉',
      'option' => '使用方法',
      'rollMode' => '判定方法',
      _ => need.title,
    };
    final labels = answer.text != null
        ? [answer.text!]
        : [
            for (final v in answer.values)
              need.choices
                      .where((c) => c.value == v)
                      .map((c) => c.label)
                      .firstOrNull ??
                  v,
          ];
    return '$head：${labels.join('、')}';
  }

  /// 宣言の操作を送る（現在地のエリアのチャンネルで処理される）。Bot の返事を読み直して画面を更新する。
  /// 送れたら true。[join] は、ほかの人の戦闘に参加するときの、そこにいる人の名前。
  Future<bool> _send(String command, {String? join}) async {
    if (_sending) return false;
    _sending = true;
    final before = _status?.prompt?.key;
    _answeredKey = before;
    _answeredAt = DateTime.now();
    setState(() {});
    _syncPrompt();
    try {
      await widget.session.adventure.command(
        command: command,
        appUserId: widget.session.userId,
        join: join,
      );
    } catch (e) {
      debugPrint('adventure send error: $e');
      _sending = false;
      _answeredKey = null;
      if (!mounted) return false;
      setState(() {});
      _syncPrompt();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(failureText('送信に失敗しました', e))));
      return false;
    }
    // Bot は処理し終えてから返事をするので、すぐに読み直せば結果（次の案内）が見える。
    // 案内が変わっていなければ（Bot が混んでいて待たずに返した、または古い Bot）、少し待ってからもう一度読む。
    await _refresh(fresh: true);
    if (_status?.prompt?.key == before) {
      await Future<void>.delayed(_afterSendDelay);
      await _refresh();
      await Future<void>.delayed(_settleDelay);
      await _refresh();
    }
    _sending = false;
    if (!mounted) return true;
    setState(() {});
    _syncPrompt();
    // 宣言のあと（所持金や状態が変わる）は、宣言できることを読み直す
    if (_status?.prompt == null) unawaited(_loadChoices());
    return true;
  }

  /// 宣言できることの1つを宣言する。採取なら、続けて採取できるように覚える。
  /// 入力の情報が届いていれば（今の Bot）、入力と確認を Bot の案内と同じ窓で手元で済ませて、1回で宣言する。やめてもサーバーには何も送らない。
  /// 製作（レシピ）は、レシピと素材を窓で選んでから、選んだ内容を確認して宣言する。
  /// 1回で宣言できないもの（完成品に名前を付けるレシピなど）は、?dec 行動名 を送り、Bot の案内に答えながら宣言する。
  /// 宣言を終えたら、結果（判定の成否・入手と、データベースに記録した内容）を窓で見せる。
  /// [quick] なら宣言の確認を出さない（「続けて採取する」）。[fromList] は、スキルなどの一覧の窓で選んだとき。
  /// 採取・製作は、続けて宣言する回数（採取は今日の残り回数まで）を宣言の確認の窓の中で選べ、その回数だけ続けて宣言する。
  /// 途中で宣言できなくなったら（回数を使い切った・ジルダが足りないなど）そこで止め、結果はまとめて窓で見せる。
  /// 宣言の一覧で選んだものを宣言する。レシピ書の入口なら、そのレシピ書を開いたところから始める。
  Future<void> _chooseDeclaration(String value, {bool fromList = false}) {
    final book = readRecipeBookValue(value);
    return book == null
        ? _declare(value, fromList: fromList)
        : _declare(book.$1, book: book.$2, fromList: fromList);
  }

  /// スキル・アイテム・レシピの一覧を、戦闘の「使用するスキル」と同じ窓で出し、選んだものを宣言する。
  /// 宣言をやめたら（取消）、戦闘と同じく一覧に戻る。窓を閉じたら終わる。
  Future<void> _openDeclareList(AdventureChoiceKind kind) async {
    if (_declaring || _processing || localPrompt != null) return;
    final (title, question) = _listTexts(kind);
    while (mounted) {
      final status = _status;
      final group = status == null
          ? null
          : _declarationGroups(status).where((g) => g.kind == kind).firstOrNull;
      if (group == null) break;
      final local = LocalPrompt(
        title: title,
        text: question,
        choices: [
          for (final c in group.choices)
            AdventureNeedChoice(value: c.value, label: c.title),
        ],
        buttons: const [cancelButton],
      );
      final reply = await askLocal(local);
      final value = reply == null
          ? null
          : local.read(reply)?.values.firstOrNull;
      if (value == null || !mounted) break;
      // 窓は開いたまま、中身を宣言の入力・確認に替える
      endLocalPrompt();
      await _chooseDeclaration(value, fromList: true);
      if (!_cancelled) return;
    }
    if (mounted) _endLocal();
  }

  /// 食事のセット効果の内容の一覧を開いて、選んだものを宣言する。
  /// [facility] があれば、その施設の食事のセット効果を先に出す。
  Future<void> _openFoodSets([String facility = '']) async {
    if (_declaring || _processing || localPrompt != null) return;
    final sets = _choices?.foodSets ?? const <FoodSet>[];
    final set = await showFoodSets(context, sets, facility: facility);
    if (set != null && mounted) await _declare(set.label);
  }

  Future<void> _declare(
    String label, {
    bool quick = false,
    String? book,
    bool fromList = false,
  }) async {
    _cancelled = false;
    if (isGatheringLabel(label)) _repeatGather = label;
    _lastDeclared = label;
    final info = _declarationOf(label);
    if (info == null || !info.oneShot) {
      // 新しい宣言なので、前と同じ文面の案内でも、もう一度窓を開く
      _shownKey = null;
      await _send('?dec $label');
      return;
    }
    _autoConfirm = false;
    if (_sending || localPrompt != null) return;
    final request = AdventureDeclareRequest(label)..book = book;
    final picks = <String>[];
    AdventureDeclareOutcome? done;
    final results = <AdventureResult>[];
    var stopped = '';
    Future<bool> ask(AdventureNeed need) async {
      final answer = await _askNeed(need, request);
      if (answer == null || !mounted) return false;
      request.answer(need, answer);
      picks.add(_pickText(need, answer));
      return true;
    }

    try {
      if (info.number &&
          !await ask(
            const AdventureNeed(
              kind: 'number',
              title: 'GMまたはエリア指定の目標値を入力してください。',
            ),
          )) {
        return;
      }
      if (info.targets != null && !await ask(info.targets!)) return;
      for (final dish in info.dishes) {
        if (!await ask(dish)) return;
      }
      if (info.options.isNotEmpty &&
          !await ask(
            AdventureNeed(
              kind: 'option',
              title: '使用方法を選択してください。',
              choices: info.options,
            ),
          )) {
        return;
      }
      if (info.rollChoices > 0 &&
          !await ask(
            AdventureNeed(
              kind: 'rollMode',
              title: '判定方法を選択してください。',
              choices: [
                const AdventureNeedChoice(value: 'normal', label: '通常の判定'),
                AdventureNeedChoice(
                  value: 'choose',
                  label: '${info.rollChoices}回振って選ぶ',
                ),
              ],
            ),
          )) {
        return;
      }
      // 製作は、レシピと素材をサーバーに聞きながら選び、選んだ内容の確認の文章を受け取る
      // 支払いのあるものは、選んだ内容での確認の文章（今持っている数と予定の数・料金の合計）を受け取る
      var (preview, detail) = (info.preview, info.detail);
      final trade = _isTrade(label, info);
      final paid = trade || info.held.isNotEmpty || info.dishes.isNotEmpty;
      var once = false;
      if (info.recipe || paid) {
        final confirm = await _previewDeclaration(request);
        if (confirm == null || !mounted) return;
        (preview, detail) = (confirm.message, confirm.detail);
        once = confirm.once;
      }
      // 採取・製作は続けて宣言する回数を、購入・交換とクエストの受注はまとめて行う数を、確認の窓の中で選べる
      // （何の宣言かを見てから決められるように、先には聞かない）
      // （食事セット効果は、レシピ書のものも1日に1回なので、出さない）
      final bundle = info.maxQuantity > 1;
      final (countLabel, countUnit, maxCount) = quick || (once && !bundle)
          ? ('', '回', 1)
          : _countOf(label, info);
      var (count, times, note) = (1, 1, '');
      // 支払いがあれば、続けての採取でも確認を出す（支払う前に、必ず今の数と予定の数を見せる）
      while (!quick || paid) {
        // 宣言の確認：Bot の確認と同じく、スキルと処理予定に「宣言」「取消」
        final reply = await askLocal(
          LocalPrompt(
            text: [preview.isEmpty ? label : preview, ...picks].join('\n'),
            kind: 'declaration',
            detail: detail,
            area: info.area,
            countLabel: countLabel,
            countUnit: countUnit,
            countNote: note,
            count: count,
            maxCount: maxCount,
            buttons: const [
              BattlePromptButton(label: '宣言', command: '?y', style: 'success'),
              cancelButton,
            ],
          ),
        );
        if (!mounted) return;
        if (reply == '?y') break;
        final picked = readPromptCount(reply);
        if (picked == null) {
          _cancelled = reply == '?n';
          return;
        }
        note = '';
        if (picked == count) continue;
        // まとめて行う数は、1回の宣言で送る
        final together = trade || bundle;
        final before = request.quantity;
        if (together) request.quantity = picked;
        if (paid) {
          // 支払いがあれば、予定の数をその数（回数）の分に直す。断られたら、理由を出して前の数に戻す
          if (!together) request.times = picked;
          final confirm = await _previewDeclaration(
            request,
            onRefused: (reason) => note = '$picked$countUnitにはできません。$reason',
          );
          request.times = null;
          // 数え直すあいだに窓を閉じたら、やめる
          if (!mounted || !sheetOpen) return;
          if (confirm == null) {
            if (note.isEmpty) return;
            request.quantity = before;
            continue;
          }
          (preview, detail) = (confirm.message, confirm.detail);
        }
        count = picked;
        if (!together) times = picked;
      }
      done = await _submitDeclaration(request);
      if (done != null) results.add(done.result);
      // 2回目からは確認を出さずに、同じ入力で続けて宣言する
      for (var i = 2; done != null && i <= times && mounted; i++) {
        if (_entering || (_status?.battle ?? false)) break;
        if (_declarationOf(label) == null) {
          stopped = '$i回目：${_choices?.unavailable[label] ?? 'もう宣言できません。'}';
          break;
        }
        // 「N回振って選ぶ」の選んだ判定は、その回だけのもの
        request.rollPick = null;
        done = await _submitDeclaration(request);
        if (done == null) {
          stopped = '$i回目：宣言できませんでした。';
          break;
        }
        results.add(done.result);
      }
    } finally {
      // 一覧から選んで取消したら、窓は閉じずに一覧へ戻る
      if (fromList && _cancelled && results.isEmpty) {
        endLocalPrompt();
      } else {
        _endLocal();
      }
    }
    if (results.isEmpty || !mounted) return;
    _cancelled = false;
    // 進行ロールの結果は、戦闘の画面の中で見せる（遭遇したら戦闘、しなければ1回ずつの進行）。窓は出さない
    if (done?.run case final run?) {
      if (!_entering &&
          !(_status?.battle ?? false) &&
          !run.steps.any((r) => r.encounter)) {
        _run = run;
        _openBattle();
      }
      return;
    }
    await _showResult(
      results.length == 1 && stopped.isEmpty
          ? results.single
          : AdventureResult.combine(results, stopped: stopped),
      reuse: quick,
    );
    if (info.service == 'questDeliver') await _pickQuestReward(info.quest);
  }

  /// 全滅ロール（戦闘が閉じたあとも《戦闘不能》《発狂》のままのとき。町エリアでは、支払いと回復だけ）：
  /// 支払うものの、今の数と予定の数を確かめてから行い、結果と記録した内容を窓で見せる。
  Future<void> _wipeRoll(FallenState fallen) async {
    if (_declaring || _processing || localPrompt != null) return;
    final town = _status?.area.town ?? false;
    setState(() => _declaring = true);
    try {
      final answer = await askLocal(
        LocalPrompt(
          text: [
            town
                ? '付いている状態をすべて解除して、リソースを全回復します。'
                : '1d6を振ります。結果に応じて蘇生され、最後に訪れた町エリアに移動します（出目が1のときは、ロストすることがあります）。',
            if (fallen.cost.isNotEmpty) fallen.cost,
          ].join('\n\n'),
          title: town ? '蘇生を受ける' : '',
          kind: 'wipe',
          buttons: [
            BattlePromptButton(
              label: town ? '蘇生を受ける' : 'ロールを振る',
              command: '?y',
              style: 'success',
            ),
            cancelButton,
          ],
        ),
      );
      if (answer != '?y' || !mounted) return;
      final String result;
      _sending = true;
      setState(() {});
      _syncPrompt();
      try {
        final outcome = await widget.session.adventure.wipe(
          appUserId: widget.session.userId,
        );
        result = outcome.text;
        // 状態・現在地・所持金が変わったので、読み直す
        await _refresh(fresh: true);
        await _loadChoices();
      } catch (e) {
        debugPrint('adventure wipe error: $e');
        if (mounted) _notice(failureText('全滅ロールを送れませんでした', e));
        return;
      } finally {
        _sending = false;
        if (mounted) {
          setState(() {});
          _syncPrompt();
        }
      }
      if (!mounted) return;
      await askLocal(
        LocalPrompt(
          text: result,
          kind: 'result',
          buttons: const [
            BattlePromptButton(label: '閉じる', command: '?n', style: 'secondary'),
          ],
        ),
      );
    } finally {
      _endLocal();
      if (mounted) setState(() => _declaring = false);
    }
  }

  /// 購入・交換か（料金と入手する数に、選んだ数を掛けて、1回で行う）。
  static bool _isTrade(String label, AdventureDeclaration info) =>
      info.service == 'shop' || isPurchaseLabel(label);

  /// 確認の窓の中で選ぶ数の、見出し・単位・上限（採取・製作・交換の回数と、購入・受注する数。ほかは1回だけ）。
  (String, String, int) _countOf(String label, AdventureDeclaration info) {
    if (isGatheringLabel(label)) {
      final left = _choices?.gatherLeft;
      final limit = _choices?.gatherLimit ?? defaultGatherLimit;
      return (
        left == null ? '続けて採取する回数' : '続けて採取する回数（今日の残り$left/$limit回）',
        '回',
        maxGatherCount(left, limit),
      );
    }
    if (_isTrade(label, info)) {
      if (isExchangeLabel(label)) return ('交換する回数', '回', maxPurchaseQuantity);
      // 「土×4」のようにまとめて売る品は、選ぶ数が何個ずつかを書く
      final pack = purchasePack(label);
      return pack > 1
          ? ('購入する数・1組は$pack個', '組', maxPurchaseQuantity)
          : ('購入する数', '個', maxPurchaseQuantity);
    }
    if (info.maxQuantity > 1) {
      return ('受注する数（達成は1個ずつです。討伐する数なども、受注した数だけ必要です）', '個', info.maxQuantity);
    }
    return info.recipe
        ? ('続けて製作する回数（SPや素材が足りなくなったら、そこで止まります）', '回', maxCraftCount)
        : ('', '回', 1);
  }

  /// 所有品を売る：売れるものと値段を読み、売るものと数を窓で選んでから、確認して1回で宣言する。
  Future<void> _sell() async {
    if (_declaring || _processing || localPrompt != null) return;
    setState(() => _declaring = true);
    AdventureDeclareOutcome? done;
    try {
      final offer = await widget.session.adventure.sale(
        me: widget.session.userId,
      );
      if (!mounted) return;
      if (offer.message.isNotEmpty) {
        _notice(offer.message);
        return;
      }
      final sales = await showSaleSheet(
        context,
        offer,
        onInfo: (sheetContext, name) => showCreationDetail(
          sheetContext,
          name,
          widget.session.database.text,
        ),
      );
      if (sales == null || !mounted) return;
      final request = AdventureDeclareRequest(offer.label)..sales = sales;
      final confirm = await _previewDeclaration(request);
      if (confirm == null || !mounted) return;
      final answer = await askLocal(
        LocalPrompt(
          text: confirm.message,
          kind: 'declaration',
          area: true,
          buttons: const [
            BattlePromptButton(label: '売る', command: '?y', style: 'success'),
            cancelButton,
          ],
        ),
      );
      if (answer != '?y' || !mounted) return;
      done = await _submitDeclaration(request);
    } catch (e) {
      debugPrint('adventure sale error: $e');
      if (mounted) _notice(failureText('所有品を読み込めませんでした', e));
    } finally {
      _endLocal();
      if (mounted) setState(() => _declaring = false);
    }
    if (done != null && mounted) await _showResult(done.result);
  }

  /// まだ報酬を受け取れないクエストの全文（[label] は宣言の名前）。届いていなければ空。
  String _blockedDetail(String label) =>
      _choices?.unavailableDetails[label] ?? '';

  /// まだ報酬を受け取れないクエストの全文と、その理由（今持っている数・進み具合など）を窓で見せる。
  Future<void> _showBlockedQuest(String label) async {
    final detail = _blockedDetail(label);
    if (detail.isEmpty || _processing || _declaring || localPrompt != null) {
      return;
    }
    await askLocal(
      LocalPrompt(
        text: _choices?.unavailable[label] ?? '',
        kind: 'blocked',
        detail: detail,
        buttons: const [
          BattlePromptButton(label: '閉じる', command: '?n', style: 'secondary'),
        ],
      ),
    );
    _endLocal();
  }

  /// 納品で「1つ選べる特別報酬」が出たら、続けて選んでもらう。閉じても、あとで「宣言できること」から選べる。
  Future<void> _pickQuestReward(String quest) async {
    final choices = _choices;
    if (!mounted || choices == null || (_status?.battle ?? false)) return;
    final rewards = choices.rewardsOf(quest);
    if (rewards.isEmpty) return;
    final chosen = await _pickFacilityChoice(
      quest,
      '特別報酬を1つ選択',
      'quest',
      rewards,
    );
    if (chosen != null && mounted) await _declare(chosen.value);
  }

  @override
  Future<GainRecordOutcome> recordGain(String item, String list) => widget
      .session
      .character
      .recordGain(appUserId: widget.session.userId, item: item, list: list);

  @override
  Future<GainRecordOutcome> dismissGain(String item) => widget.session.character
      .dismissGain(appUserId: widget.session.userId, item: item);

  /// 記録待ちの入手の鍵（顔ぶれが変わったかを見分ける）。
  static String _gainsKey(List<PendingGain> gains) =>
      [for (final g in gains) g.label].join('\n');

  /// 宣言の結果を窓で見せる：処理結果（判定の成否・入手など）と、データベースに記録した内容。
  /// 入手したアイテムがあれば、先に記録先のリストを選んでもらって記録する（[reuse] なら、前に選んだアイテムは同じリストへ）。
  /// 採取の結果で、まだ続けて採取できるなら「続けて採取する」も出す。
  Future<void> _showResult(AdventureResult result, {bool reuse = false}) async {
    if (_showingResult || !mounted) return;
    // 戦闘が始まったら、ここまでの結果と記録は、戦闘の画面の中（参加者を集めるところと結果）に出る
    if (_status?.battle ?? false) return;
    _showingResult = true;
    final gather = _gatherAgainLabel;
    final repeat = gather != null && gather == _lastDeclared;
    _lastDeclared = null;
    var again = false;
    try {
      final filing = await _fileGains(reuse: reuse);
      if (!mounted) return;
      final local = LocalPrompt(
        text: result.describe(
          filed: filing.records,
          pending: [for (final g in filing.left) g.label],
        ),
        kind: 'result',
        buttons: [
          if (repeat)
            const BattlePromptButton(
              label: '続けて採取する',
              command: '?y',
              style: 'success',
            ),
          const BattlePromptButton(
            label: '閉じる',
            command: '?n',
            style: 'secondary',
          ),
        ],
      );
      again = await askLocal(local) == '?y';
    } finally {
      _showingResult = false;
      _endLocal();
    }
    // 施設のボタンからの宣言の途中でも続けられるように、ここから同じ採取を宣言する（確認は、支払いがあるときだけ出す）
    if (again && mounted && gather != null) {
      _autoConfirm = true;
      await _declare(gather, quick: true);
    }
  }

  /// 記録待ちの入手の記録先を選んでもらって記録し、読み直す。
  Future<GainFilingResult> _fileGains({bool reuse = false}) async {
    final gains = _status?.gains ?? const <PendingGain>[];
    if (gains.isEmpty) return const GainFilingResult();
    _askedGains = _gainsKey(gains);
    final filing = await fileGains(gains, reuse: reuse);
    _askedGains = _gainsKey(filing.left);
    if (mounted && filing.records.isNotEmpty) {
      _sending = true;
      try {
        await _refresh(fresh: true);
      } finally {
        _sending = false;
      }
      // 持っている数が変わったので、宣言できることも読み直す
      unawaited(_loadChoices());
    }
    return filing;
  }

  /// 記録待ちの入手を記録する窓を開く（戦闘のあと・あとで記録するにしたもの）。記録したら、その内容を窓で見せる。
  Future<void> _openGains() async {
    if (_showingResult || !mounted) return;
    _showingResult = true;
    try {
      final filing = await _fileGains();
      if (!mounted || filing.records.isEmpty) return;
      await askLocal(
        LocalPrompt(
          text: filing.lines.join('\n'),
          kind: 'result',
          buttons: const [
            BattlePromptButton(label: '閉じる', command: '?n', style: 'secondary'),
          ],
        ),
      );
    } finally {
      _showingResult = false;
      _endLocal();
    }
  }

  /// まだ聞いていない記録待ちの入手があれば、記録先を選ぶ窓を出す（戦闘で得たドロップなど）。
  /// ほかの窓を出しているあいだ・操作を送っているあいだ・戦闘中は、終わってから出す。
  Future<void> _askNewGains() async {
    final status = _status;
    if (status == null || status.gains.isEmpty || status.battle) return;
    if (_gainsKey(status.gains) == _askedGains) return;
    if (!mounted ||
        !widget.active ||
        _showingResult ||
        _sending ||
        _needsLogin ||
        localPrompt != null ||
        _sheetPrompt != null) {
      return;
    }
    await _openGains();
  }

  /// まだ見せていない宣言の結果が届いていたら、窓で見せる（案内に答えながら宣言したとき）。
  /// ほかの窓を出しているあいだ・操作を送っているあいだは、終わってから見せる。
  Future<void> _showNewResult() async {
    final result = _status?.result;
    if (result == null || result.id == widget.session.seenResultId) return;
    if (!mounted ||
        !widget.active ||
        _showingResult ||
        _sending ||
        localPrompt != null ||
        _sheetPrompt != null) {
      return;
    }
    widget.session.seenResultId = result.id;
    await _showResult(result);
  }

  /// 宣言できることのうち、[label] のもの。読んでいなければ null。
  AdventureDeclaration? _declarationOf(String label) {
    for (final c in _choices?.choices ?? const <AdventureDeclaration>[]) {
      if (c.label == label) return c;
    }
    return null;
  }

  /// 製作の入力（レシピ・素材・使用方法など）をサーバーに聞きながら集め、確認に出す文章を返す。
  /// まだ何も振らず、何も記録しない。やめた・宣言できないときは null。
  /// 完成品に名前を付けるものなど、手元で済ませられないものは、Bot の案内に答えながら宣言する。
  Future<AdventureDeclareOutcome?> _previewDeclaration(
    AdventureDeclareRequest request, {
    void Function(String reason)? onRefused,
  }) async {
    final refuse = onRefused ?? _notice;
    var fallback = false;
    request.preview = true;
    try {
      for (var round = 0; round < 16; round++) {
        final outcome = await _postDeclaration(request);
        if (!mounted) return null;
        switch (outcome.status) {
          case 'confirm':
            return outcome;
          case 'need':
            final need = outcome.need;
            if (need == null) {
              refuse('宣言できませんでした。');
              return null;
            }
            final answer = await _askNeed(need, request);
            if (answer == null || !mounted) return null;
            request.answer(need, answer);
          case 'stepwise':
            fallback = true;
            return null;
          default:
            refuse(outcome.message.isEmpty ? '宣言できませんでした。' : outcome.message);
            unawaited(_loadChoices());
            return null;
        }
      }
    } catch (e) {
      debugPrint('adventure preview error: $e');
      if (mounted) refuse(failureText('宣言できませんでした', e));
    } finally {
      request.preview = null;
      if (fallback && mounted) {
        _endLocal();
        _shownKey = null;
        await _send('?dec ${request.label}');
      }
    }
    return null;
  }

  /// 集めた入力で、1回で宣言する（/api/adventure/declare）。サーバーが入力の不足を返したら（対象で使用方法が変わる・
  /// 「N回振って選ぶ」の判定など）、窓で答えてもらって送り直す。処理し終えたら、その結果を返す（終えていなければ null）。
  Future<AdventureDeclareOutcome?> _submitDeclaration(
    AdventureDeclareRequest request,
  ) async {
    var fallback = false;
    try {
      for (var round = 0; round < 8; round++) {
        final outcome = await _postDeclaration(request);
        if (!mounted) return null;
        switch (outcome.status) {
          case 'done':
            // この結果は、宣言を終えたところで窓に出す（読み直しで届いても、もう一度は出さない）
            if (outcome.resultId.isNotEmpty)
              widget.session.seenResultId = outcome.resultId;
            _sending = true;
            try {
              await _refresh(fresh: true);
              // 所持金や回数が変わったので、宣言できることを読み直す（続けて採取できるかも、これで分かる）
              await _loadChoices();
            } finally {
              _sending = false;
            }
            return outcome;
          case 'need':
            final need = outcome.need;
            if (need == null) {
              _notice('宣言できませんでした。');
              return null;
            }
            // やめたら、サーバーには何も送らない
            final answer = await _askNeed(need, request);
            if (answer == null || !mounted) return null;
            request.answer(need, answer);
          case 'stepwise':
            fallback = true;
            return null;
          default:
            final reason = outcome.message.isEmpty
                ? '宣言できませんでした。'
                : outcome.message;
            unawaited(_loadChoices());
            // 記録の途中で断られたときは、何を記録して何を取り消したかを窓で見せる
            if (outcome.records.isNotEmpty) {
              await _showFailure(reason, outcome.records);
            } else {
              _notice(reason);
            }
            return null;
        }
      }
    } catch (e) {
      debugPrint('adventure declare error: $e');
      if (mounted) _notice(failureText('宣言できませんでした', e));
    } finally {
      // 1回で宣言できないものは、Bot の案内に答えながら宣言する
      if (fallback && mounted) {
        _endLocal();
        _shownKey = null;
        await _send('?dec ${request.label}');
      }
    }
    return null;
  }

  /// 宣言できなかった理由と、記録の内容（実行したコマンド・取り消したコマンドの表示）を窓で見せる。
  Future<void> _showFailure(String reason, List<String> records) async {
    if (!mounted) return;
    _endLocal();
    await askLocal(
      LocalPrompt(
        text: ['✥宣言できませんでした', reason, ...records].join('\n\n'),
        kind: 'result',
        buttons: const [
          BattlePromptButton(label: '閉じる', command: '?n', style: 'secondary'),
        ],
      ),
    );
    _endLocal();
  }

  /// 宣言をサーバーに送る（送っているあいだは処理中にする）。
  Future<AdventureDeclareOutcome> _postDeclaration(
    AdventureDeclareRequest request,
  ) async {
    _sending = true;
    setState(() {});
    _syncPrompt();
    try {
      return await widget.session.adventure.declare(
        request,
        appUserId: widget.session.userId,
      );
    } finally {
      _sending = false;
      if (mounted) {
        setState(() {});
        _syncPrompt();
      }
    }
  }

  /// 「続けて採取する」：同じ採取をもう一度宣言し、宣言の確認は窓を開かずに済ませる。
  Future<void> _gatherAgain() async {
    final label = _repeatGather;
    if (label == null || _processing || _declaring) return;
    _autoConfirm = true;
    await _declare(label, quick: true);
  }

  /// 続けて採取できる採取（宣言できることにまだあるもの）。無ければ null。
  String? get _gatherAgainLabel {
    final label = _repeatGather;
    final status = _status;
    if (label == null ||
        status == null ||
        status.battle ||
        status.prompt != null) {
      return null;
    }
    final choices = _choices;
    // 今日の回数を使い切ったなど、もう宣言できない採取は出さない
    if (choices != null && !choices.choices.any((c) => c.label == label)) {
      return null;
    }
    return label;
  }

  void _notice(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// ほかの方の、途中で止まった宣言を閉じる（?dec close）。その方の途中の宣言は取り消されるので、確かめてから送る。
  Future<void> _closeOthers() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('ほかの方の宣言を閉じますか？'),
        content: const Text(
          'このエリアで途中になっている宣言を取り消します。'
          '通常のルールの操作ではありません。宣言した方が離れて止まってしまったときに使ってください。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('やめる'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('閉じる'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await _send('?dec close');
  }

  /// パーティーから離脱する（?leave party）。確かめてから送る。
  Future<void> _leaveParty() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('パーティーから離脱しますか？'),
        content: const Text('離脱すると、仲間の移動や進行には同行しなくなります。あとからもう一度参加できます。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('やめる'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('離脱する'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await _send('?leave party');
  }

  /// 宣言の一覧に無い行動（行き先・クエスト受注など）の、説明と行き先を開く。
  /// 行き先を選んだら、確かめてから現在地を移す（?set area）。ほかは、ログの画面で宣言する。
  /// 施設の行動の説明を開く。[blockedReason] があれば、宣言できない理由として出し、「ログで宣言する」は出さない。
  /// [progressLabel] があれば「進行ロールを宣言する」を出し、押されたらその名前を返す（呼んだ側が宣言する）。
  Future<String?> _showActionInfo(
    AdventureFacility facility,
    String action, {
    String? blockedReason,
    String? progressLabel,
  }) async {
    final status = _status;
    if (status == null) return null;
    final detail = facility.detailOf(action);
    // 行き先は、エリアのデータから読めたものに、宣言の一覧にある移動を合わせる
    // （説明が届かない古い Bot や、データの書き方で読めない行き先でも、宣言できる移動は選べるように）
    var destinations = detail?.destinations ?? const <AdventureDestination>[];
    if (facility.travels(action) && !status.battle) {
      if (_choices == null || _choicesArea != status.area.name) {
        await _loadChoices();
        if (!mounted) return null;
      }
      final choices = _choices;
      if (choices != null) {
        final offered = travelDestinationsFor(
          _asChoices(choices),
          facility: facility.name,
          area: status.area.name,
          known: [for (final d in destinations) d.name],
        );
        destinations = [
          ...offered,
          for (final d in destinations)
            if (!offered.any((o) => o.name == d.name)) d,
        ];
      }
    }
    final result = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _ActionInfoSheet(
        facility: facility.name,
        action: action,
        detail: detail,
        destinations: destinations,
        // 行き先があるときは、小さな地図で場所を見せる（読めなければ出さない）
        miniMap: destinations.isEmpty
            ? null
            : widget.session.areaMap.map(
                me: widget.session.userId,
                areas: {for (final d in destinations) d.name}.toList(),
              ),
        // 戦闘中・ほかの方の宣言中は移動できない
        canTravel:
            !status.battle &&
            (status.prompt == null || status.prompt!.forMe || _oneShot),
        blockedReason: blockedReason,
        progressLabel: progressLabel,
        onChoose: (value) => Navigator.of(sheetContext).pop(value),
      ),
    );
    if (!mounted || result == null) return null;
    if (result is String) return result;
    if (result is AdventureDestination) {
      await _declareTravel(facility.name, result, detail?.text ?? '');
    } else {
      _setLogMode(true);
    }
    return null;
  }

  /// 行き先への移動を宣言する。宣言できることにその行き先があれば、?dec 行動名 で選ぶ
  /// （料金の支払いと移動の条件は Bot が確かめ、いつもの確認へ進む）。
  /// 一覧に無い行き先（進行ロールがまだなど、条件を満たしていない、または Bot が自動で扱えない）へは移動しない。理由だけ見せる。
  Future<void> _declareTravel(
    String facility,
    AdventureDestination destination,
    String detail,
  ) async {
    if (_declaring || _processing) return;
    AdventureChoice? choice;
    setState(() => _declaring = true);
    try {
      final choices = await _readyChoices();
      if (choices == null || !mounted) return;
      choice = travelChoiceFor(
        choices,
        facility: facility,
        destination: destination.name,
        area: _status?.area.name,
      );
      if (choice != null) {
        // 払う通貨を選べる行き先は、選んだほう
        final picked = choices.any((c) => c.value == destination.value);
        await _declare(picked ? destination.value : choice.value);
        return;
      }
      // 宣言できない行き先へは移動しない（手動の ?set area も送らない）。理由（ジルダが足りない・進行ロールがまだなど）を見せる
      final blocked = travelBlockedReason(
        detail,
        // 《戦闘不能》などで行動できないなら、進行ロールより先に、そのことを伝える
        unavailable:
            _choices?.fallen?.reason ??
            unavailableTravelReason(
              _choices?.unavailable ?? const {},
              facility: facility,
              destination: destination.name,
              area: _status?.area.name,
            ),
      );
      _notice('「${destination.name}」へは今は移動できません。$blocked');
    } finally {
      if (mounted) setState(() => _declaring = false);
    }
  }

  /// 施設のボタンで宣言する。宣言できることから、その施設の手段を選び、?dec 行動名 を送る。
  /// 手段が1つならそのまま選び、いくつもあれば窓で選んでもらう。宣言の確認は、いつもの窓で開く。
  Future<void> _declareFacility(String facility, String action) async {
    if (_declaring || _processing) return;
    final current = _status;
    if (current == null || current.battle) return;
    setState(() => _declaring = true);
    try {
      final choices = await _readyChoices();
      final status = _status;
      if (choices == null || status == null || !mounted) return;
      final matches = choicesForFacility(
        choices,
        facility: facility,
        action: action,
        area: status.area.name,
        facilities: [for (final f in status.area.facilities) f.name],
      );
      final place = [
        ...status.area.facilities,
        ...status.area.commonShop,
      ].where((f) => f.name == facility).firstOrNull;
      final service = place?.serviceOf(action) ?? '';
      // クエストと交換は、今は宣言できないものも理由をつけて一覧に出す
      final waiting = [
        if (service == 'quest' || isExchangeAction(action))
          ...choicesForFacility(
            [
              for (final label in (_choices?.unavailable ?? const {}).keys)
                BattleChoice(value: label, label: label),
            ],
            facility: facility,
            action: action,
            area: status.area.name,
            facilities: [for (final f in status.area.facilities) f.name],
          ),
      ];
      final blocked = [
        for (final c in waiting)
          (c.title, _choices?.unavailable[c.value] ?? ''),
      ];
      if (matches.isEmpty && blocked.isEmpty) {
        // 今は宣言できない理由（進行ロールがまだ、など）を窓で見せる。手動の入力（ログで宣言）は勧めない
        final detail = place?.detailOf(action)?.text ?? '';
        final progress = choices
            .where((c) => c.value.startsWith('進行・'))
            .firstOrNull;
        final reason = facilityBlockedReason(
          detail,
          // 一覧が出ているときの知らせ（装備のデータの注意など）は、宣言できない理由ではない
          message: choices.isEmpty ? _choices?.message ?? '' : '',
          unavailable:
              _choices?.fallen?.reason ??
              unavailableReasonForFacility(
                _choices?.unavailable ?? const {},
                facility: facility,
                action: action,
                area: status.area.name,
                facilities: [for (final f in status.area.facilities) f.name],
              ),
        );
        if (place == null) {
          _notice('今は「$facility」で$actionを宣言できません。$reason');
          return;
        }
        setState(() => _declaring = false);
        final again = await _showActionInfo(
          place,
          action,
          blockedReason: reason,
          progressLabel: needsProgressRoll(detail) ? progress?.value : null,
        );
        if (again != null && mounted) await _declare(again);
        return;
      }
      // 購入は、1品だけでも一覧で開く（品の詳細を見てから選べるように）
      final chosen = matches.length == 1 && service != 'shop' && blocked.isEmpty
          ? matches.single
          : await _pickFacilityChoice(
              facility,
              action,
              service,
              matches,
              blocked: blocked,
              // 交換は、どのレートが適用されたかを必ず出す
              rate: ExchangeRate.describe([
                for (final c in [...matches, ...waiting])
                  ?_choices?.rateOf(c.value),
              ]),
            );
      if (chosen == null || !mounted) return;
      await _declare(chosen.value);
    } finally {
      if (mounted) setState(() => _declaring = false);
    }
  }

  /// 宣言できること。宣言の途中・ほかの方の宣言中は、知らせを出して null。まだ読んでいなければ読む。
  Future<List<BattleChoice>?> _readyChoices() async {
    final current = _status;
    if (current == null || current.battle) return null;
    final prompt = current.prompt;
    // 1回で宣言できる Bot なら、ほかの方の宣言の途中でも宣言できる（処理はキャラクターごとに分かれている）
    if (prompt != null && !prompt.forMe && !_oneShot) {
      _notice('ほかの方が宣言しています。終わってからお試しください。');
      return null;
    }
    if (prompt != null && prompt.forMe && !current.hasMenu) {
      _notice('宣言の途中です。先に続きを済ませてください。');
      return null;
    }
    if (_choices == null || _choicesArea != current.area.name) {
      await _loadChoices();
    }
    final choices = _choices;
    if (!mounted) return null;
    if (choices == null) {
      _notice(
        [
          '宣言できることを読み込めませんでした。少し待ってから、もう一度お試しください。',
          if (_choicesError.isNotEmpty) '理由：$_choicesError',
        ].join('\n'),
      );
      return null;
    }
    return _asChoices(choices);
  }

  /// 施設の手段（お買い物の品・採取の対象など）を窓で選ぶ。やめたら null。
  Future<AdventureChoice?> _pickFacilityChoice(
    String facility,
    String action,
    String service,
    List<AdventureChoice> choices, {
    List<(String, String)> blocked = const [],
    String rate = '',
  }) {
    final (color, icon, _) = _kindStyle(_serviceKind(service));
    return showModalBottomSheet<AdventureChoice>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _FacilityChoiceSheet(
        title: '$facility：$action',
        choices: choices,
        rate: rate,
        note: isExchangeAction(action) && choices.isNotEmpty
            ? '受け取るものを選んでください。黄色の札は、代わりに渡すものです。'
            : '',
        blocked: blocked,
        color: color,
        icon: isExchangeAction(action) ? Icons.swap_horiz_rounded : icon,
        onChoose: (choice) => Navigator.of(sheetContext).pop(choice),
        // 購入・交換の品は、データの詳細を見られる
        onInfo: service == 'shop'
            ? (choice) => showCreationDetail(
                sheetContext,
                purchaseItemName(choice.title),
                widget.session.database.text,
              )
            : null,
      ),
    );
  }

  /// 「ログ」：ログの画面（現在地のエリアのチャンネルの記録と入力）と、冒険の画面を切り替える。
  void _setLogMode(bool on) {
    if (_logMode == on || !_canShowLog) return;
    if (!on) FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _logMode = on);
  }

  void _openLog() => _setLogMode(true);

  /// ログインして現在地が分かっているときだけ、ログの画面を出せる。
  bool get _canShowLog => _status != null && !_needsLogin;

  @override
  Widget build(BuildContext context) => GardenPassageScope(
    passage: _passage,
    // 戦闘は、この画面の中で再生する（バトルの画面には移らない）
    child: _inBattle
        ? BattlePage(
            session: widget.session,
            active: widget.active,
            onOpenMenu: widget.onOpenMenu,
            embedded: true,
            run: _run,
            runGains: _run == null ? const [] : _status?.gains ?? const [],
            onReady: _onBattleReady,
            onFinished: _leaveBattle,
          )
        : _buildTown(context),
  );

  Widget _buildTown(BuildContext context) {
    final status = _status;
    final logMode = _logMode && _canShowLog;
    return LogSlidePage(
      name: 'adventure',
      logMode: _logMode,
      onLogMode: _setLogMode,
      header: PageHeader(
        title: logMode ? '冒険ログ' : '冒険',
        icon: logMode ? Icons.receipt_long_rounded : Icons.explore_rounded,
        onMenu: widget.onOpenMenu,
      ),
      body: _body(),
      log: _canShowLog
          ? AdventureLogPanel(
              active: widget.active && logMode,
              load: () =>
                  widget.session.adventure.log(me: widget.session.userId),
              send: (message) => widget.session.adventure.send(
                message: message,
                appUserId: widget.session.userId,
              ),
            )
          : null,
      footer: [
        // 採取は何度も続けることが多いので、終わったら同じ採取をすぐ宣言できるボタンを出しておく
        if (_gatherAgainLabel case final gather? when !_needsLogin) ...[
          Row(
            children: [
              Expanded(
                child: BattlePillButton(
                  label: _processing
                      ? '処理中…'
                      : '続けて採取する（${gatheringTitle(gather)}）',
                  style: 'success',
                  onTap: _processing || _declaring ? null : _gatherAgain,
                ),
              ),
              IconButton(
                tooltip: '続けての採取をやめる',
                onPressed: () => setState(() => _repeatGather = null),
                icon: Icon(Icons.close_rounded, color: AppColors.inkSoft),
              ),
            ],
          ),
          const SizedBox(height: 4),
        ],
        // 記録待ちの入手があれば、記録先を選ぶ窓をいつでも開ける
        if (status != null &&
            !_needsLogin &&
            !status.battle &&
            status.gains.isNotEmpty &&
            localPrompt == null) ...[
          BattlePillButton(
            label: _processing ? '処理中…' : '入手を記録する（${status.gains.length}種類）',
            style: _processing ? 'secondary' : 'primary',
            onTap: _processing || _showingResult ? null : _openGains,
          ),
          const SizedBox(height: 4),
        ],
        // 宣言の続き（確認・判定など）が届いていれば、バトルと同じように画面の下に出し続ける（探さずに開ける）
        if (_sheetPrompt case final pending? when !_needsLogin) ...[
          BattlePillButton(
            label: _processing ? '処理中…' : '続きを開く（${pending.heading}）',
            style: _processing ? 'secondary' : 'primary',
            onTap: _processing ? null : _openSheet,
          ),
          const SizedBox(height: 4),
        ],
        if (status != null && !_needsLogin)
          Row(
            children: [
              if (logMode)
                TextButton.icon(
                  onPressed: () => _setLogMode(false),
                  icon: const Icon(Icons.explore_rounded, size: 18),
                  label: const Text('冒険へ'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.raspberry,
                    backgroundColor: wallpaperPlate,
                  ),
                )
              else
                BattleLogButton(onTap: _openLog),
              const SizedBox(width: 6),
              Expanded(
                child: status.channel.isEmpty
                    ? const SizedBox.shrink()
                    : WallpaperLabel('#${status.channel}'),
              ),
            ],
          ),
      ],
    );
  }

  Widget _body() {
    final status = _status;
    if (_needsLogin) {
      return ListView(
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          AreaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionTitle(
                  icon: Icons.favorite_rounded,
                  title: '冒険に出かけましょう',
                ),
                const SizedBox(height: 6),
                Text(
                  'キャラクターにログインすると、今いるエリアとできることが表示されます。',
                  style: TextStyle(fontSize: 13, color: AppColors.inkSoft),
                ),
                const SizedBox(height: 12),
                CharacterLoginForm(
                  session: widget.session,
                  onLoggedIn: (_) => _refresh(),
                ),
              ],
            ),
          ),
        ],
      );
    }
    if (status == null) {
      return Center(
        child: _error == null
            ? const CircularProgressIndicator()
            : _ErrorCard(message: _error!, onRetry: _refresh),
      );
    }
    final area = status.area;
    final prompt = status.prompt;
    // 戦闘中・ほかの方の宣言中は、施設やスキルのボタンを押せない
    final locked =
        status.battle || (prompt != null && !prompt.forMe && !_oneShot);
    final busy = _declaring || _processing;
    return RefreshIndicator(
      onRefresh: () async {
        await _refresh();
        await _loadChoices();
      },
      child: ListView(
        controller: _scroll,
        // 中身が短いエリアでも、引っ張って読み直せるように
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 20),
        children: [
          // ログを出しているあいだも、エリアの絵は残す（上半分はこの絵から始まる）
          AreaHero(
            name: area.name,
            region: area.region,
            mark: area.name.isEmpty
                ? null
                : area.town
                ? (icon: Icons.storefront_rounded, label: '町', filled: true)
                : (icon: Icons.forest_rounded, label: 'フィールド', filled: false),
            note: status.name.isEmpty ? '' : '✿ ${status.name} が滞在中',
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            _ErrorCard(message: _error!, onRetry: _refresh),
          ],
          if (area.rules.isNotEmpty) ...[
            const SizedBox(height: AreaCard.gap),
            AreaRulesCard(rules: area.rules),
          ],
          if (area.flavor.isNotEmpty) ...[
            const SizedBox(height: AreaCard.gap),
            AreaFlavorCard(text: area.flavor),
          ],
          // 戦闘・宣言の途中など、今の状態の知らせ
          if (status.battle) ...[
            const SizedBox(height: AreaCard.gap),
            _BattleBanner(onOpen: () => _openBattle()),
          ] else if (status.hasMenu && prompt!.forMe) ...[
            // Discord で ?dec を使ったときの一覧
            const SizedBox(height: AreaCard.gap),
            _ChoiceMenu(
              prompt: prompt,
              busy: _processing,
              onChoose: (value) => _send('?s $value'),
              onCancel: () => _send('?n'),
              shopOpen: _shopOpen,
              onToggleShop: () => setState(() => _shopOpen = !_shopOpen),
            ),
          ] else if (prompt != null && !prompt.forMe) ...[
            const SizedBox(height: AreaCard.gap),
            _WaitingCard(
              prompt: prompt,
              busy: _processing,
              onClose: _closeOthers,
              blocking: !_oneShot,
            ),
          ],
          // 《戦闘不能》《発狂》で行動できないとき：理由と、全滅ロール
          if (!status.battle && _choices?.fallen != null) ...[
            const SizedBox(height: AreaCard.gap),
            FallenCard(
              fallen: _choices!.fallen!,
              town: area.town,
              onWipe: busy || locked
                  ? null
                  : () => _wipeRoll(_choices!.fallen!),
            ),
          ],
          if (area.facilities.isNotEmpty) ...[
            const SizedBox(height: AreaCard.gap),
            _FacilityList(
              facilities: area.facilities,
              town: area.town,
              busy: busy,
              onDeclare: locked ? null : _declareFacility,
              onInfo: _showActionInfo,
              foodSets: _choices?.foodSets ?? const [],
              onFoodSets: locked ? null : _openFoodSets,
            ),
          ],
          if (area.commonShop.isNotEmpty) ...[
            const SizedBox(height: AreaCard.gap),
            _CommonShopCard(
              facilities: area.commonShop,
              open: _shopOpen,
              onToggle: () => setState(() => _shopOpen = !_shopOpen),
              busy: busy,
              onDeclare: locked ? null : _declareFacility,
              onInfo: _showActionInfo,
            ),
          ],
          if (!status.battle) ...[
            const SizedBox(height: AreaCard.gap),
            _DeclarationCard(
              town: area.town,
              groups: _declarationGroups(status),
              onOpenList: locked ? null : _openDeclareList,
              // 施設の食事のセット効果は、その施設のボタンから宣言する
              foodSets: [
                for (final s in _choices?.foodSets ?? const <FoodSet>[])
                  if (s.facility.isEmpty) s,
              ],
              onFoodSets: locked ? null : _openFoodSets,
              fallen: _choices?.fallen != null,
              onSell: locked || _choices?.fallen != null ? null : _sell,
              blocked: blockedQuests(_choices?.unavailable ?? const {}),
              onBlocked: (label) => _blockedDetail(label).isEmpty
                  ? null
                  : () => _showBlockedQuest(label),
              progressBlocked: _choices == null
                  ? ''
                  : progressBlockedReason(
                      _asChoices(_choices!),
                      _choices!.unavailable,
                    ),
              message: _choices?.message ?? _choicesError,
              loaded: _choices != null,
              loading: _loadingChoices,
              busy: busy,
              onChoose: locked ? null : _chooseDeclaration,
              onReload: _loadChoices,
            ),
          ],
          if (!status.battle && status.others.isNotEmpty) ...[
            const SizedBox(height: AreaCard.gap),
            _OtherBattlesCard(
              battles: status.others,
              // 自分のパーティーに入っているあいだと、宣言の途中は、ほかの戦闘に参加しない
              onJoin:
                  _processing ||
                      _declaring ||
                      prompt != null ||
                      status.party.joined
                  ? null
                  : (member) => _send('?add party', join: member),
            ),
          ],
          if (!status.battle) ...[
            const SizedBox(height: AreaCard.gap),
            _PartyCard(
              party: status.party,
              me: status.name,
              // 宣言の途中は、パーティーを変えない
              busy: _processing || _declaring || prompt != null,
              onJoin: () => _send('?add party'),
              onLeave: _leaveParty,
            ),
          ],
        ],
      ),
    );
  }

  /// 宣言できることの枠に出すもの（種類ごと）。製作はレシピ書ごとにまとめ、もとの行動（《調理》など）は出さない。
  List<AdventureChoiceGroup> _declarationGroups(AdventureStatus status) {
    final all = _choices?.choices ?? const <AdventureDeclaration>[];
    final recipes = [
      for (final c in all)
        if (c.kind == 'recipe' && c.books.isNotEmpty) c,
    ];
    final crafting = {for (final r in recipes) r.label};
    final bookCount = <String, int>{};
    for (final r in recipes) {
      for (final b in r.books) {
        bookCount[b] = (bookCount[b] ?? 0) + 1;
      }
    }
    return [
      ...groupAdventureChoices(
        [
          for (final c in _otherChoices(status))
            if (!crafting.contains(c.value)) c,
        ],
        items: {
          for (final c in all)
            if (c.kind == 'item') c.label,
        },
      ),
      if (recipes.isNotEmpty)
        AdventureChoiceGroup(
          kind: AdventureChoiceKind.recipe,
          title: 'レシピ',
          choices: [
            for (final r in recipes)
              for (final b in r.books)
                AdventureChoice(
                  value: recipeBookValue(r.label, b),
                  // 同じレシピ書を別の行動でも使えるときは、行動の名前を添える
                  title: bookCount[b]! > 1 && r.label != b
                      ? '《$b》（${r.label}）'
                      : '《$b》',
                ),
          ],
        ),
    ];
  }

  /// 施設のボタンで扱わない、宣言できること（自分のスキルと、施設に当たらないエリアの行動）。
  List<BattleChoice> _otherChoices(AdventureStatus status) {
    final choices = _choices;
    if (choices == null) return const [];
    final all = _asChoices(choices);
    final area = status.area;
    final names = [for (final f in area.facilities) f.name];
    final covered = <String>{};
    for (final f in [...area.facilities, ...area.commonShop]) {
      for (final action in f.actions) {
        if (!f.declares(action)) continue;
        for (final c in choicesForFacility(
          all,
          facility: f.name,
          action: action,
          area: area.name,
          facilities: names,
        )) {
          covered.add(c.value);
        }
      }
    }
    return [
      for (final (i, c) in choices.choices.indexed)
        // 移動は、施設の行き先から宣言する
        // 食事セット効果は、「セット効果」の入口から宣言する
        // クエストの放棄は、活動の画面から行う
        if (!covered.contains(c.label) &&
            c.kind != 'mealSet' &&
            c.service != 'questAbandon' &&
            !(c.area && c.label.startsWith('移動・')))
          all[i],
    ];
  }
}

/// 種類ごとの、一覧の窓の見出しと案内（入口のボタンの名前にも使う）。
(String, String) _listTexts(AdventureChoiceKind kind) => switch (kind) {
  AdventureChoiceKind.item => ('アイテムを宣言', '使用するアイテムを選択してください。'),
  AdventureChoiceKind.recipe => ('レシピを宣言', '使用するレシピ書を選択してください。'),
  _ => ('スキルを宣言', '使用するスキルを選択してください。'),
};

/// 宣言できること（施設のボタンで扱わないもの）。どれも同じ形のボタンで並べる。
/// エリアの行動（進行・採取など）は、押すと宣言する。数の多いスキル・アイテム・レシピは入口だけを出し、押すと一覧の窓が開く。
class _DeclarationCard extends StatelessWidget {
  const _DeclarationCard({
    required this.town,
    required this.groups,
    required this.onOpenList,
    this.foodSets = const [],
    required this.onFoodSets,
    required this.onSell,
    this.fallen = false,
    this.blocked = const [],
    required this.onBlocked,
    this.progressBlocked = '',
    required this.message,
    required this.loaded,
    required this.loading,
    required this.busy,
    required this.onChoose,
    required this.onReload,
  });

  final bool town;
  final List<AdventureChoiceGroup> groups;

  /// スキル・アイテム・レシピの一覧の窓を開く（null なら押せない）。
  final ValueChanged<AdventureChoiceKind>? onOpenList;

  /// 持っている食べ物で受ける食事のセット効果（今は選べないものも入る）。1つも無ければ入口を出さず、どれも選べなければ押せない。
  final List<FoodSet> foodSets;
  final VoidCallback? onFoodSets;

  /// 所有品を売る窓を開く（町エリアだけ）。
  final VoidCallback? onSell;

  /// 《戦闘不能》《発狂》で行動できない（所有品も売れない）。
  final bool fallen;

  /// まだ報酬を受け取れない（納品できない）受注中のクエスト。
  final List<BlockedQuest> blocked;

  /// まだ報酬を受け取れないクエスト（宣言の名前）の全文を窓で見せる。全文が届いていなければ null。
  final VoidCallback? Function(String label) onBlocked;

  /// 進行ロールを今は振れない理由（達成済みなど。振れる・進行ロールが無いなら空）。
  final String progressBlocked;
  final String message;
  final bool loaded;
  final bool loading;
  final bool busy;
  final ValueChanged<String>? onChoose;
  final VoidCallback onReload;

  @override
  Widget build(BuildContext context) {
    AdventureChoiceGroup? groupOf(AdventureChoiceKind kind) =>
        groups.where((g) => g.kind == kind).firstOrNull;
    // 入口のボタン（スキル・アイテム・レシピ）
    Widget entry(AdventureChoiceKind kind, String counted) {
      final (color, icon, _) = _kindStyle(kind);
      final count = groupOf(kind)?.choices.length ?? 0;
      return _ChoiceTile(
        key: ValueKey('declare-${kind.name}'),
        choice: AdventureChoice(value: '', title: _listTexts(kind).$1),
        caption: count == 0 ? '今使える$countedはありません' : '使える$counted：$count',
        empty: count == 0,
        color: color,
        icon: icon,
        onTap: busy || onOpenList == null || count == 0
            ? null
            : () => onOpenList!(kind),
      );
    }

    final (foodColor, foodIcon, foodCaption) = _kindStyle(
      AdventureChoiceKind.foodSet,
    );
    final eatable = FoodSet.anyAvailable(foodSets);
    final tiles = <Widget>[
      // エリアの行動
      for (final g in groups)
        if (!_listedKinds.contains(g.kind))
          for (final c in g.choices)
            _ChoiceTile(
              choice: c,
              caption: g.title,
              color: _kindStyle(g.kind).$1,
              icon: _kindStyle(g.kind).$2,
              onTap: busy || onChoose == null ? null : () => onChoose!(c.value),
            ),
      if (loaded) ...[
        entry(AdventureChoiceKind.skill, 'スキル'),
        entry(AdventureChoiceKind.item, 'アイテム'),
        if (groupOf(AdventureChoiceKind.recipe) != null)
          entry(AdventureChoiceKind.recipe, 'レシピ書'),
        if (foodSets.isNotEmpty)
          _ChoiceTile(
            key: const ValueKey('food-sets'),
            choice: const AdventureChoice(value: '', title: 'セット効果'),
            caption: eatable ? foodCaption : FoodSet.blockedNote(foodSets),
            empty: !eatable,
            color: foodColor,
            icon: foodIcon,
            onTap: busy || !eatable ? null : onFoodSets,
          ),
      ],
      if (town)
        _ChoiceTile(
          key: const ValueKey('sell-button'),
          choice: const AdventureChoice(value: '', title: '所有品を売る'),
          caption: fallen ? '行動できないあいだは売れません' : '町なら何処でも、価値と同じ値段',
          empty: fallen,
          color: const Color(0xFF9A8FB0),
          icon: Icons.balance_rounded,
          onTap: busy ? null : onSell,
        ),
    ];
    final note = !loaded
        ? (loading
              ? '読み込んでいます…'
              : [
                  '読み込めませんでした。右上から読み直せます。',
                  if (message.isNotEmpty) '理由：$message',
                ].join('\n'))
        : message;
    return AreaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            icon: Icons.auto_awesome_rounded,
            title: '宣言できること',
            trailing: loading || busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : IconButton(
                    tooltip: '読み直す',
                    onPressed: onReload,
                    icon: Icon(
                      Icons.refresh_rounded,
                      size: 18,
                      color: AppColors.inkSoft,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
          ),
          const SizedBox(height: 4),
          Text(
            town
                ? '施設で宣言する以外の、今できることです。\n町では、所有品のアイテムを使えます。'
                : '進行・採取・スキルなど、今できることです。\nここでは、所持品に入れたアイテムだけを使えます。',
            style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
          ),
          if (note.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              note,
              style: TextStyle(fontSize: 13, color: AppColors.inkSoft),
            ),
          ],
          if (progressBlocked.isNotEmpty)
            _BlockedChoice(name: '進行ロール', reason: progressBlocked),
          const SizedBox(height: 4),
          for (final tile in tiles)
            Padding(padding: const EdgeInsets.only(top: 6), child: tile),
          if (blocked.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              'まだ報酬を受け取れないクエスト',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: AppColors.ink,
              ),
            ),
            for (final q in blocked)
              _BlockedChoice(
                name: q.name,
                reason: q.reason,
                onTap: onBlocked(q.label),
              ),
          ],
        ],
      ),
    );
  }
}

/// 数が多いので、入口だけを出して一覧の窓で選ぶ種類。
const _listedKinds = {
  AdventureChoiceKind.skill,
  AdventureChoiceKind.item,
  AdventureChoiceKind.recipe,
};

/// 今は宣言できないもの1つ（名前と理由）。[onTap] があれば「クエストの全文を見る」を出す。
class _BlockedChoice extends StatelessWidget {
  const _BlockedChoice({required this.name, required this.reason, this.onTap});

  final String name;
  final String reason;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: AppColors.inkSoft,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          reason,
          style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.inkSoft),
        ),
        if (onTap != null)
          TextButton(
            onPressed: onTap,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.raspberry,
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 32),
              visualDensity: VisualDensity.compact,
            ),
            child: const Text('クエストの全文を見る', style: TextStyle(fontSize: 12)),
          ),
      ],
    ),
  );
}

/// 共通商店を開く・閉じるボタン。
class _CommonShopToggle extends StatelessWidget {
  const _CommonShopToggle({required this.open, required this.onToggle});

  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: AreaActionButton(
      key: const ValueKey('common-shop-toggle'),
      label: open ? '共通商店を閉じる' : '共通商店を開く',
      icon: open ? Icons.expand_less_rounded : Icons.storefront_rounded,
      tooltip: open ? '共通商店を閉じる' : '共通商店を開く',
      onTap: onToggle,
    ),
  );
}

/// 共通商店（町エリアなら何処でも利用できるお店）。ボタンで開くと、店ごとに「購入」を出す。
class _CommonShopCard extends StatelessWidget {
  const _CommonShopCard({
    required this.facilities,
    required this.open,
    required this.onToggle,
    required this.busy,
    required this.onDeclare,
    required this.onInfo,
  });

  final List<AdventureFacility> facilities;
  final bool open;
  final VoidCallback onToggle;
  final bool busy;
  final void Function(String facility, String action)? onDeclare;
  final void Function(AdventureFacility facility, String action) onInfo;

  @override
  Widget build(BuildContext context) => AreaCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle(icon: Icons.storefront_rounded, title: '共通商店'),
        const SizedBox(height: 4),
        Text(
          '町エリアなら何処でも利用できるお店です。',
          style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
        ),
        const SizedBox(height: 8),
        _CommonShopToggle(open: open, onToggle: onToggle),
        if (open)
          for (final f in facilities) ...[
            const SizedBox(height: 8),
            _FacilityTile(
              facility: f,
              onDeclare: busy || onDeclare == null
                  ? null
                  : (action) => onDeclare!(f.name, action),
              onInfo: (action) => onInfo(f, action),
            ),
          ],
      ],
    ),
  );
}

/// 大きな苺色のボタン。
class _GradientButton extends StatelessWidget {
  const _GradientButton({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Container(
        height: 54,
        decoration: BoxDecoration(
          gradient: AppColors.gradient,
          borderRadius: BorderRadius.circular(27),
          boxShadow: [
            BoxShadow(
              color: AppColors.raspberry.withValues(alpha: 0.14),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(27),
            onTap: enabled ? onPressed : null,
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, color: AppColors.onAccent, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: const TextStyle(
                      color: AppColors.onAccent,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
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

/// パーティー。メンバーを並べ、結成・参加・離脱のボタンを出す。
/// だれもいなければ「結成」、ほかの人がいれば「参加」、入っていれば「離脱」。
class _PartyCard extends StatelessWidget {
  const _PartyCard({
    required this.party,
    required this.me,
    required this.busy,
    required this.onJoin,
    required this.onLeave,
  });

  final AdventureParty party;
  final String me;
  final bool busy;
  final VoidCallback onJoin;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final locked = party.locked.isNotEmpty;
    final enabled = !busy && !locked;
    final label = party.joined
        ? '離脱する'
        : party.members.isEmpty
        ? 'パーティーを結成する'
        : 'パーティーに参加する';
    return AreaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            icon: Icons.groups_rounded,
            title: 'パーティー',
            trailing: Text(
              '${party.members.length}人',
              style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
            ),
          ),
          const SizedBox(height: 8),
          if (party.members.isEmpty)
            Text(
              'まだだれも組んでいません。結成すると、同じエリアの仲間が参加でき、移動や進行を一緒に行えます。',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.inkSoft,
                height: 1.5,
              ),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final m in party.members)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: m == me
                          ? AppColors.blush.withValues(alpha: 0.6)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: m == me ? AppColors.raspberry : AppColors.blush,
                      ),
                    ),
                    child: Text(
                      m == me ? '$m（自分）' : m,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
              ],
            ),
          if (locked) ...[
            const SizedBox(height: 8),
            Text(
              party.locked,
              style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
            ),
          ],
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: party.joined
                ? TextButton.icon(
                    onPressed: enabled ? onLeave : null,
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: Text(label),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.danger,
                    ),
                  )
                : FilledButton.icon(
                    onPressed: enabled ? onJoin : null,
                    icon: Icon(
                      party.members.isEmpty
                          ? Icons.flag_rounded
                          : Icons.group_add_rounded,
                      size: 18,
                    ),
                    label: Text(label),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.raspberry,
                      foregroundColor: AppColors.onAccent,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// 種類ごとの色と印。
(Color, IconData, String) _kindStyle(AdventureChoiceKind kind) =>
    switch (kind) {
      AdventureChoiceKind.lodging => (
        const Color(0xFFA98BE6),
        Icons.bed_rounded,
        'ゆっくり休んで、HP・SP・SAN・MPを全回復',
      ),
      AdventureChoiceKind.shop => (
        const Color(0xFFF59A6B),
        Icons.shopping_bag_rounded,
        'お買い物',
      ),
      AdventureChoiceKind.progress => (
        const Color(0xFF4FBF9C),
        Icons.explore_rounded,
        '先へ進む',
      ),
      AdventureChoiceKind.travel => (
        const Color(0xFF3FA7C9),
        Icons.map_rounded,
        'ほかのエリアへ移る',
      ),
      AdventureChoiceKind.gathering => (
        const Color(0xFF7CB956),
        Icons.eco_rounded,
        '素材を集める',
      ),
      AdventureChoiceKind.capture => (
        const Color(0xFF5FA6E8),
        Icons.pets_rounded,
        'エネミーを捕まえる',
      ),
      AdventureChoiceKind.quest => (
        const Color(0xFFC58A2B),
        Icons.assignment_rounded,
        'クエスト',
      ),
      AdventureChoiceKind.skill => (
        AppColors.raspberry,
        Icons.auto_awesome_rounded,
        '戦闘の外で使えるスキル',
      ),
      AdventureChoiceKind.item => (
        const Color(0xFFD08A3C),
        Icons.backpack_rounded,
        '持っているアイテムを使う',
      ),
      AdventureChoiceKind.recipe => (
        const Color(0xFFB07A52),
        Icons.menu_book_rounded,
        'レシピ書を開いて、作るものを選ぶ',
      ),
      AdventureChoiceKind.foodSet => (
        foodSetColor,
        Icons.bakery_dining_rounded,
        '食べ物をまとめて食べる（1日1回）',
      ),
    };

/// 宣言できる手段の一覧。種類（と施設）ごとにまとめて並べる。
class _ChoiceMenu extends StatelessWidget {
  const _ChoiceMenu({
    required this.prompt,
    required this.busy,
    required this.onChoose,
    required this.onCancel,
    required this.shopOpen,
    required this.onToggleShop,
  });

  final BattlePrompt prompt;
  final bool busy;
  final ValueChanged<String> onChoose;
  final VoidCallback onCancel;

  /// 共通商店の品を開いているか（品が多いので、ふだんは畳んでおく）。
  final bool shopOpen;
  final VoidCallback onToggleShop;

  @override
  Widget build(BuildContext context) {
    final all = groupAdventureChoices(prompt.choices);
    bool isShop(AdventureChoiceGroup g) =>
        g.kind == AdventureChoiceKind.shop &&
        g.title.startsWith(commonShopPrefix);
    final groups = [
      for (final g in all)
        if (!isShop(g)) g,
    ];
    final shop = [
      for (final g in all)
        if (isShop(g)) g,
    ];
    return AreaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            icon: Icons.auto_awesome_rounded,
            title: 'なにをしますか？',
            trailing: busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : TextButton.icon(
                    onPressed: onCancel,
                    icon: const Icon(Icons.close_rounded, size: 16),
                    label: const Text('やめる'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.inkSoft,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
          ),
          for (final group in groups) ...[
            const SizedBox(height: 14),
            _ChoiceGroup(group: group, enabled: !busy, onChoose: onChoose),
          ],
          if (shop.isNotEmpty) ...[
            const SizedBox(height: 14),
            _CommonShopToggle(open: shopOpen, onToggle: onToggleShop),
            if (shopOpen)
              for (final group in shop) ...[
                const SizedBox(height: 14),
                _ChoiceGroup(group: group, enabled: !busy, onChoose: onChoose),
              ],
          ],
        ],
      ),
    );
  }
}

class _ChoiceGroup extends StatelessWidget {
  const _ChoiceGroup({
    required this.group,
    required this.enabled,
    required this.onChoose,
  });

  final AdventureChoiceGroup group;
  final bool enabled;
  final ValueChanged<String> onChoose;

  @override
  Widget build(BuildContext context) {
    final (color, icon, caption) = _kindStyle(group.kind);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Text(
              group.title,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: AppColors.inkSoft),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        for (final choice in group.choices)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: _ChoiceTile(
              choice: choice,
              color: color,
              icon: icon,
              onTap: enabled ? () => onChoose(choice.value) : null,
            ),
          ),
      ],
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    super.key,
    required this.choice,
    this.caption = '',
    this.empty = false,
    required Color color,
    required this.icon,
    required this.onTap,
    this.onInfo,
  }) : color = empty ? const Color(0xFFB8A9AF) : color;

  final AdventureChoice choice;

  /// 中に宣言できるものが1つも無い入口か（色を落として、押せないことを見せる）。
  final bool empty;

  /// 名前の下に小さく出す説明（種類・使える数など）。
  final String caption;
  final Color color;
  final IconData icon;
  final VoidCallback? onTap;

  /// 詳細を見る。無ければボタンを出さない。
  final VoidCallback? onInfo;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: empty ? 0.5 : 1),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [color.withValues(alpha: 0.55), color],
                  ),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 18, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      choice.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: empty ? AppColors.inkSoft : AppColors.ink,
                      ),
                    ),
                    if (caption.isNotEmpty)
                      Text(
                        caption,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.inkSoft,
                        ),
                      ),
                    if (choice.paysItem) ...[
                      const SizedBox(height: 4),
                      _PriceTag(choice: choice),
                    ],
                  ],
                ),
              ),
              if (choice.price != null && !choice.paysItem) ...[
                const SizedBox(width: 8),
                _PriceTag(choice: choice),
              ],
              if (onInfo != null)
                IconButton(
                  tooltip: '詳細を見る',
                  visualDensity: VisualDensity.compact,
                  onPressed: onInfo,
                  icon: Icon(Icons.info_outline_rounded, color: color),
                )
              else if (!empty) ...[
                const SizedBox(width: 4),
                Icon(Icons.chevron_right_rounded, color: color),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 手段の料金の札。アイテムで払う対価は名前が長いので、折り返せるようにする。
class _PriceTag extends StatelessWidget {
  const _PriceTag({required this.choice});

  final AdventureChoice choice;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF3D6),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.toll_rounded, size: 13, color: Color(0xFFD9A021)),
        const SizedBox(width: 3),
        Flexible(
          child: Text(
            '${choice.price} ${choice.unit}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Color(0xFFB07A12),
            ),
          ),
        ),
      ],
    ),
  );
}

/// ほかの人の宣言の途中。宣言した人が離れて止まったときのために、だれでも閉じられる。
class _WaitingCard extends StatelessWidget {
  const _WaitingCard({
    required this.prompt,
    required this.busy,
    required this.onClose,
    this.blocking = true,
  });

  final BattlePrompt prompt;
  final bool busy;
  final VoidCallback onClose;

  /// ほかの方の宣言が終わるまで、こちらの宣言を待つか。1回で宣言できる Bot では待たない（知らせだけ出す）。
  final bool blocking;

  @override
  Widget build(BuildContext context) => AreaCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (blocking)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              Icon(
                Icons.people_alt_rounded,
                size: 18,
                color: AppColors.inkSoft,
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                blocking
                    ? 'ほかの方が宣言しています。終わるまで少しお待ちください。'
                    : 'ほかの方が宣言しています。あなたの宣言は、そのまま行えます。',
                style: TextStyle(fontSize: 13, color: AppColors.inkSoft),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: busy ? null : onClose,
            icon: const Icon(Icons.close_rounded, size: 16),
            label: const Text('この宣言を閉じる'),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.inkSoft,
              visualDensity: VisualDensity.compact,
            ),
          ),
        ),
      ],
    ),
  );
}

/// 同じエリアで、ほかの人が始めている戦闘。自分の操作は止めず、戦闘を始める前なら参加できる。
class _OtherBattlesCard extends StatelessWidget {
  const _OtherBattlesCard({required this.battles, required this.onJoin});

  final List<OtherBattle> battles;

  /// 参加する（そこにいる人の名前を渡す）。null なら今は参加できない。
  final void Function(String member)? onJoin;

  @override
  Widget build(BuildContext context) => AreaCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(icon: Icons.shield_rounded, title: 'ほかの冒険者の戦闘'),
        for (final battle in battles) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  battle.members.join('、'),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.ink,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              if (battle.canJoin)
                FilledButton.icon(
                  onPressed: onJoin == null
                      ? null
                      : () => onJoin!(battle.members.first),
                  icon: const Icon(Icons.group_add_rounded, size: 18),
                  label: const Text('参加する'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.raspberry,
                    foregroundColor: AppColors.onAccent,
                  ),
                )
              else
                Text(
                  '戦闘中',
                  style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
                ),
            ],
          ),
        ],
      ],
    ),
  );
}

/// 戦闘の画面が開いているとき。
class _BattleBanner extends StatelessWidget {
  const _BattleBanner({required this.onOpen});

  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => AreaCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          icon: Icons.shield_rounded,
          title: '戦闘が始まっています',
          color: AppColors.danger,
        ),
        const SizedBox(height: 6),
        Text(
          '遭遇・探索・戦闘のあいだは、戦場の画面で操作します。',
          style: TextStyle(fontSize: 13, color: AppColors.inkSoft),
        ),
        const SizedBox(height: 12),
        _GradientButton(
          label: '戦場を開く',
          icon: Icons.shield_rounded,
          onPressed: onOpen,
        ),
      ],
    ),
  );
}

/// 施設の名前に合う印。
IconData facilityIcon(String name) {
  if (name.contains('宿')) return Icons.hotel_rounded;
  if (name.contains('酒場')) return Icons.local_bar_rounded;
  if (name.contains('市場') || name.contains('店') || name.contains('商')) {
    return Icons.storefront_rounded;
  }
  if (name.contains('教会') || name.contains('神殿') || name.contains('聖堂')) {
    return Icons.church_rounded;
  }
  if (name.contains('ギルド')) return Icons.flag_rounded;
  if (name.contains('港')) return Icons.sailing_rounded;
  if (name.contains('城')) return Icons.castle_rounded;
  if (name.contains('鍛冶') || name.contains('工房')) {
    return Icons.handyman_rounded;
  }
  return Icons.place_rounded;
}

/// できることの名前に合う印。
IconData facilityActionIcon(String action, [String service = '']) {
  if (action.contains('宿泊')) return Icons.bed_rounded;
  if (action.contains('購入')) return Icons.shopping_bag_rounded;
  if (action.contains('売却')) return Icons.sell_rounded;
  if (isExchangeAction(action)) return Icons.swap_horiz_rounded;
  if (action.contains('食')) return Icons.restaurant_rounded;
  if (action.contains('治療') || action.contains('回復')) {
    return Icons.healing_rounded;
  }
  if (action.contains('修理') || action.contains('鍛')) {
    return Icons.build_rounded;
  }
  if (action.contains('採取')) return Icons.eco_rounded;
  if (action.contains('依頼') || action.contains('クエスト')) {
    return Icons.assignment_rounded;
  }
  if (action.contains('移動') || isTravelAction(action)) {
    return Icons.map_rounded;
  }
  // 名前で決まらないものは、中身の種類に合う印にする
  return switch (service) {
    'recovery' || 'treatment' => Icons.healing_rounded,
    'repair' => Icons.build_rounded,
    'shop' => Icons.shopping_bag_rounded,
    'meal' => Icons.restaurant_rounded,
    'gathering' => Icons.eco_rounded,
    'travel' => Icons.map_rounded,
    'quest' => Icons.assignment_rounded,
    _ => Icons.star_rounded,
  };
}

/// 施設の行動の中身の種類に当たる、宣言の手段の種類。
AdventureChoiceKind _serviceKind(String service) => switch (service) {
  'recovery' => AdventureChoiceKind.lodging,
  'shop' || 'repair' || 'treatment' || 'meal' => AdventureChoiceKind.shop,
  'gathering' => AdventureChoiceKind.gathering,
  'quest' => AdventureChoiceKind.quest,
  _ => AdventureChoiceKind.skill,
};

/// 施設と、そこでできること。1列に並べ、行動はボタンにする（宿泊・購入・採取は宣言できる。ほかはまだ押せない）。
class _FacilityList extends StatelessWidget {
  const _FacilityList({
    required this.facilities,
    required this.town,
    required this.busy,
    required this.onDeclare,
    required this.onInfo,
    required this.foodSets,
    required this.onFoodSets,
  });

  final List<AdventureFacility> facilities;
  final bool town;

  /// 食事のセット効果の全部。1つも届いていなければ、食事のできる施設にもボタンを出さない。
  final List<FoodSet> foodSets;

  /// 食事のセット効果の一覧を開く（null なら押せない）。
  final void Function(String facility)? onFoodSets;

  /// 宣言を進めているあいだ（ボタンを押せない）。
  final bool busy;

  /// 施設の行動を宣言する（null なら押せない）。
  final void Function(String facility, String action)? onDeclare;

  /// 宣言の一覧に無い行動の、説明と行き先を開く。
  final void Function(AdventureFacility facility, String action) onInfo;

  @override
  Widget build(BuildContext context) => AreaCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          icon: town ? Icons.storefront_rounded : Icons.signpost_rounded,
          title: town ? '町の施設' : 'エリアの見どころ',
          trailing: busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : null,
        ),
        for (final f in facilities) ...[
          const SizedBox(height: 8),
          _FacilityTile(
            facility: f,
            onDeclare: busy || onDeclare == null
                ? null
                : (action) => onDeclare!(f.name, action),
            onInfo: (action) => onInfo(f, action),
            hasFoodSets: foodSets.isNotEmpty,
            // この施設の食事も、持っている食べ物も、選べるセット効果が無ければ押せない
            onFoodSets:
                onFoodSets == null || !FoodSet.anyAvailable(foodSets, f.name)
                ? null
                : () => onFoodSets!(f.name),
          ),
        ],
      ],
    ),
  );
}

class _FacilityTile extends StatelessWidget {
  const _FacilityTile({
    required this.facility,
    required this.onDeclare,
    required this.onInfo,
    this.hasFoodSets = false,
    this.onFoodSets,
  });

  final AdventureFacility facility;
  final ValueChanged<String>? onDeclare;
  final ValueChanged<String> onInfo;

  /// 食事のできる施設に「セット効果」を出すか。
  final bool hasFoodSets;

  /// 「セット効果」を押したとき（null なら押せない）。
  final VoidCallback? onFoodSets;

  @override
  Widget build(BuildContext context) => AreaTile(
    icon: facilityIcon(facility.name),
    title: facility.name,
    children: [
      if (facility.actions.isNotEmpty) ...[
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final a in facility.actions)
              AreaActionButton(
                label: a,
                icon: facilityActionIcon(a, facility.serviceOf(a)),
                declarable: facility.offers(a),
                // 行き先を選ぶ行動と、宣言の一覧に無い行動は、説明の窓を開く（読むだけなので、いつでも押せる）
                onTap: facility.declares(a)
                    ? (onDeclare == null ? null : () => onDeclare!(a))
                    : () => onInfo(a),
              ),
            // 食事のできる施設では、セット効果の一覧も開ける
            if (hasFoodSets &&
                facility.actions.any((a) => facility.serviceOf(a) == 'meal'))
              AreaActionButton(
                label: 'セット効果',
                icon: _kindStyle(AdventureChoiceKind.foodSet).$2,
                onTap: onDeclare == null ? null : onFoodSets,
              ),
          ],
        ),
      ],
    ],
  );
}

/// 施設の手段（お買い物の品・採取の対象）を選ぶ窓。
class _FacilityChoiceSheet extends StatelessWidget {
  const _FacilityChoiceSheet({
    required this.title,
    required this.choices,
    required this.color,
    required this.icon,
    required this.onChoose,
    this.onInfo,
    this.note = '',
    this.rate = '',
    this.blocked = const [],
  });

  final String title;

  /// 選び方の説明（交換など）。無ければ出さない。
  final String note;

  /// 適用された交換のレートと、その理由。交換でなければ空。
  final String rate;
  final List<AdventureChoice> choices;

  /// 今は選べないもの（名前と理由）。選べるもののあとに並べる。
  final List<(String, String)> blocked;
  final Color color;
  final IconData icon;
  final ValueChanged<AdventureChoice> onChoose;

  /// 詳細を見る（購入・交換の品）。無ければ詳細のボタンを出さない。
  final ValueChanged<AdventureChoice>? onInfo;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: GardenPopup(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.7,
      ),
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(icon: icon, title: title, color: color),
          const SizedBox(height: 8),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                if (rate.isNotEmpty) ...[
                  DataCard(text: rate),
                  const SizedBox(height: 8),
                ],
                if (note.isNotEmpty)
                  Text(
                    note,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: AppColors.inkSoft,
                    ),
                  ),
                for (final c in choices)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: _ChoiceTile(
                      choice: c,
                      color: color,
                      icon: icon,
                      onTap: () => onChoose(c),
                      onInfo: onInfo == null ? null : () => onInfo!(c),
                    ),
                  ),
                for (final (name, reason) in blocked)
                  _BlockedChoice(name: name, reason: reason),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// 宣言の一覧に無い行動の説明。エリアのデータの文章と、行き先（あれば）を出す。
/// 行き先を選ぶと [AdventureDestination]、「ログで宣言する」を押すと true を返す。
class _ActionInfoSheet extends StatelessWidget {
  const _ActionInfoSheet({
    required this.facility,
    required this.action,
    required this.detail,
    this.destinations = const [],
    required this.canTravel,
    required this.onChoose,
    this.blockedReason,
    this.progressLabel,
    this.miniMap,
  });

  /// 行き先の小さな地図に使う、世界地図のピン（行き先のまとまりの名前付き）。
  final Future<AreaMapStatus>? miniMap;

  final String facility;
  final String action;
  final AdventureActionDetail? detail;

  /// 今は宣言できない理由。あれば上に出し、「ログで宣言する」は出さない。
  final String? blockedReason;

  /// 先に宣言する進行ロール（押されたら、この名前を返す）。
  final String? progressLabel;

  /// 選べる行き先（エリアのデータと、宣言の一覧の移動を合わせたもの）。
  final List<AdventureDestination> destinations;
  final bool canTravel;
  final ValueChanged<Object> onChoose;

  @override
  Widget build(BuildContext context) {
    final text = detail?.text ?? '';
    return SafeArea(
      child: GardenPopup(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.75,
        ),
        margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle(
              icon: facilityActionIcon(action),
              title: '$facility：$action',
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  if (blockedReason case final reason?) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.raspberry.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        reason,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: AppColors.raspberry,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (text.isNotEmpty)
                    SelectableText(
                      text,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.6,
                        color: AppColors.ink,
                      ),
                    )
                  else if (destinations.isEmpty)
                    Text(
                      'この行動の説明は、まだ届いていません。',
                      style: TextStyle(fontSize: 13, color: AppColors.inkSoft),
                    ),
                  if (destinations.isNotEmpty) ...[
                    if (miniMap case final map?) _miniMap(map),
                    const SizedBox(height: 12),
                    Text(
                      canTravel ? '行き先を選ぶと、移動を宣言します' : '今は移動できません',
                      style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
                    ),
                    for (final d in destinations)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: _DestinationTile(
                          destination: d,
                          onTap: canTravel ? () => onChoose(d) : null,
                        ),
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: blockedReason != null
                  ? _blockedButton(context)
                  : TextButton.icon(
                      onPressed: () => onChoose(true),
                      icon: const Icon(Icons.receipt_long_rounded, size: 18),
                      label: const Text('ログで宣言する'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.raspberry,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// 行き先の小さな地図（ピンの位置が決まっているものだけ）。地図の行き先のピンを押しても選べる。
  Widget _miniMap(Future<AreaMapStatus> map) => FutureBuilder<AreaMapStatus>(
    future: map,
    builder: (context, snap) {
      final status = snap.data;
      if (status == null) return const SizedBox.shrink();
      final mini = AreaMiniMap(
        status: status,
        areas: {for (final d in destinations) d.name}.toList(),
        onTapArea: canTravel
            ? (area) => onChoose(destinations.firstWhere((d) => d.name == area))
            : null,
      );
      if (!mini.hasPins) return const SizedBox.shrink();
      return Padding(padding: const EdgeInsets.only(top: 12), child: mini);
    },
  );

  /// 宣言できないときのボタン：進行ロールがまだなら「進行ロールを宣言する」、ほかは「閉じる」。
  Widget _blockedButton(BuildContext context) {
    final label = progressLabel;
    if (label == null) {
      return TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('閉じる'),
      );
    }
    return FilledButton.icon(
      onPressed: () => onChoose(label),
      icon: const Icon(Icons.directions_walk_rounded, size: 18),
      label: const Text('進行ロールを宣言する'),
      style: FilledButton.styleFrom(backgroundColor: AppColors.raspberry),
    );
  }
}

class _DestinationTile extends StatelessWidget {
  const _DestinationTile({required this.destination, required this.onTap});

  final AdventureDestination destination;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.blush),
        ),
        child: Row(
          children: [
            Icon(
              Icons.map_rounded,
              size: 18,
              color: onTap == null ? AppColors.inkSoft : AppColors.raspberry,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                destination.name,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.ink,
                ),
              ),
            ),
            if (destination.fare.isNotEmpty)
              Text(
                destination.fare,
                style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
              ),
            if (onTap != null)
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppColors.raspberry,
              ),
          ],
        ),
      ),
    ),
  );
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => AreaCard(
    child: Row(
      children: [
        Icon(Icons.cloud_off_rounded, color: AppColors.inkSoft),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: TextStyle(fontSize: 13, color: AppColors.ink),
          ),
        ),
        TextButton(onPressed: onRetry, child: const Text('再読み込み')),
      ],
    ),
  );
}
