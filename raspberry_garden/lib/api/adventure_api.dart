import '../utils/discord_text.dart';
import '../models/adventure_status.dart';
import '../models/battle_status.dart';
import '../models/discord_message.dart';
import '../models/sale.dart';
import 'api_client.dart';
import 'battle_api.dart';

/// 冒険の画面の読み書き。宣言の操作は、現在地のエリアのチャンネルで処理される。
class AdventureApi {
  const AdventureApi(this._api);

  final ApiClient _api;

  /// 今いるエリアと、宣言の案内。ログインしていないときは 409 の ApiException になる。
  /// [last] は前に読んだもの。変わっていなければ、中身を受け取らずに [last] をそのまま返す。
  Future<AdventureStatus> status({
    required String me,
    AdventureStatus? last,
  }) async {
    final data =
        await _api.get(
              '/api/adventure',
              query: {'me': me},
              seen: last?.tag ?? '',
            )
            as Map<String, dynamic>;
    if (last != null && data['same'] == true) return last;
    return AdventureStatus.fromJson(data);
  }

  /// 今宣言できることと、宣言に要る入力（チャンネルには何も出さない）。
  Future<AdventureChoices> choices({required String me}) async {
    final data =
        // スキルや所有品が多いほど時間がかかるので、ほかの読み込みより長く待つ
        await _api.get(
              '/api/adventure/choices',
              query: {'me': me},
              timeout: const Duration(seconds: 90),
            )
            as Map<String, dynamic>;
    return AdventureChoices(
      message: data['message']?.toString() ?? '',
      gatherLeft: (data['gatherLeft'] as num?)?.toInt(),
      gatherLimit: (data['gatherLimit'] as num?)?.toInt() ?? defaultGatherLimit,
      unavailable: {
        for (final u in data['unavailable'] as List<dynamic>? ?? [])
          if (u is Map<String, dynamic> && u['label'] != null)
            u['label'].toString(): u['reason']?.toString() ?? '',
      },
      unavailableDetails: {
        for (final u in data['unavailable'] as List<dynamic>? ?? [])
          if (u is Map<String, dynamic> &&
              u['label'] != null &&
              (u['detail']?.toString() ?? '').isNotEmpty)
            u['label'].toString(): u['detail'].toString(),
      },
      unavailableRates: {
        for (final u in data['unavailable'] as List<dynamic>? ?? [])
          if (u is Map<String, dynamic> && u['label'] != null)
            u['label'].toString(): ?ExchangeRate.fromJson(u['rate']),
      },
      choices: [
        for (final c in data['choices'] as List<dynamic>? ?? [])
          AdventureDeclaration.fromJson(c as Map<String, dynamic>),
      ],
      foodSets: [
        for (final s in data['foodSets'] as List<dynamic>? ?? [])
          if (s is Map<String, dynamic>) FoodSet.fromJson(s),
      ],
      fallen: FallenState.fromJson(data['fallen']),
    );
  }

  /// 今いる町で売れる所有品と、その値段（読むだけ）。
  Future<SaleOffer> sale({required String me}) async => SaleOffer.fromJson(
    await _api.get(
          '/api/adventure/sale',
          query: {'me': me},
          timeout: const Duration(seconds: 90),
        )
        as Map<String, dynamic>,
  );

  /// 1回で宣言する。処理はサーバーだけで済み、結果（処理結果の行）がそのまま返る。
  /// 入力が足りなければ need、アプリではまだ1回で宣言できないものは stepwise が返る。
  Future<AdventureDeclareOutcome> declare(
    AdventureDeclareRequest request, {
    required String appUserId,
  }) async {
    final data =
        await _api.post('/api/adventure/declare', {
              'appUserId': appUserId,
              ...request.toJson(),
            })
            as Map<String, dynamic>;
    return AdventureDeclareOutcome.fromJson(data);
  }

  /// 宣言の操作（?dec・?dec 行動名・?s 番号・?y・?n）を送る。結果は現在地のエリアのチャンネルに出る。
  /// [join] は、ほかの人の戦闘に参加するとき（?add party）の、そこにいる人の名前。
  Future<void> command({
    required String command,
    required String appUserId,
    String? join,
  }) async {
    await _api.post('/api/adventure/command', {
      'message': command,
      'appUserId': appUserId,
      'with': ?join,
    });
  }

  /// 戦闘が閉じたあとも《戦闘不能》《発狂》のままのときの全滅ロール（町エリアでは、支払いと回復だけ）。
  /// ダイスロールの結果と、データベースに記録した内容を返す。
  Future<WipeRollOutcome> wipe({required String appUserId}) async {
    final data =
        // パーティーの全員の記録を1つずつ行うので、長めに待つ
        await _api.post('/api/adventure/wipe', {
              'message': '全滅ロール',
              'appUserId': appUserId,
            }, timeout: const Duration(seconds: 70))
            as Map<String, dynamic>;
    return WipeRollOutcome.fromJson(data);
  }

  /// 緊急停止。参加している戦闘・探索、途中の宣言、途中まで振った進行ロール、パーティーへの参加を打ち切る。
  /// [battle] はバトルの画面で押したか（画面に出ている戦闘は、参加していなくても終わる）。
  Future<EmergencyStopOutcome> emergencyStop({
    required String appUserId,
    required bool battle,
  }) async {
    final data =
        await _api.post('/api/adventure/stop', {
              'appUserId': appUserId,
              'battle': battle,
            })
            as Map<String, dynamic>;
    return EmergencyStopOutcome.fromJson(data);
  }

  /// ログから発言する。現在地のエリアのチャンネルに出し、コマンドならそのチャンネルで実行される。
  Future<void> send({
    required String message,
    required String appUserId,
  }) async {
    await _api.speak('/api/adventure/send', {
      'message': message,
      'appUserId': appUserId,
    });
  }

  /// 現在地のエリアのチャンネルの最近の発言（古い順）。
  /// [last] は前に読んだもの。変わっていなければ、中身を受け取らずに [last] をそのまま返す。
  Future<AdventureLog> log({required String me, AdventureLog? last}) async {
    final data =
        await _api.get(
              '/api/adventure/log',
              query: {'me': me},
              seen: last?.tag ?? '',
            )
            as Map<String, dynamic>;
    if (last != null && data['same'] == true) return last;
    return AdventureLog.fromJson(data);
  }
}

/// 緊急停止の結果。done は打ち切ったもの、problems は行えなかったこと（どちらも、画面に出す文章）。
class EmergencyStopOutcome {
  const EmergencyStopOutcome({this.done = const [], this.problems = const []});

  factory EmergencyStopOutcome.fromJson(
    Map<String, dynamic> json,
  ) => EmergencyStopOutcome(
    done: [for (final d in json['done'] as List<dynamic>? ?? []) d.toString()],
    problems: [
      for (final p in json['problems'] as List<dynamic>? ?? []) p.toString(),
    ],
  );

  final List<String> done;
  final List<String> problems;
}

/// 《戦闘不能》《発狂》で行動できないこと。text は画面の知らせ、reason は行動1つずつに出す理由。
/// wipe は今、全滅ロールを行えるか（動ける仲間がいれば行えない）、cost は支払うものの、今の数と予定の数。
class FallenState {
  const FallenState({
    required this.state,
    this.text = '',
    this.reason = '',
    this.wipe = false,
    this.cost = '',
  });

  /// 行動できるとき（サーバーが送ってこないとき）は null。
  static FallenState? fromJson(Object? json) => json is Map<String, dynamic>
      ? FallenState(
          state: json['state']?.toString() ?? '',
          text: json['text']?.toString() ?? '',
          reason: json['reason']?.toString() ?? '',
          wipe: json['wipe'] == true,
          cost: json['cost']?.toString() ?? '',
        )
      : null;

  final String state;
  final String text;
  final String reason;
  final bool wipe;
  final String cost;
}

/// エリアのチャンネルの記録。
class AdventureLog {
  const AdventureLog({
    required this.channel,
    required this.messages,
    this.tag = '',
  });

  factory AdventureLog.fromJson(Map<String, dynamic> data) => AdventureLog(
    channel: data['channel']?.toString() ?? '',
    messages: [
      for (final m in data['messages'] as List<dynamic>? ?? [])
        DiscordMessage.fromJson(m as Map<String, dynamic>),
    ],
    tag: data['tag']?.toString() ?? '',
  );

  /// サーバーが付けた返事の印（次に読むときに送る）。付けないサーバーでは空。
  final String tag;
  final String channel;
  final List<DiscordMessage> messages;
}

/// 今宣言できること。message は宣言できない理由（戦闘中など。無ければ空）。
/// unavailable は、エリア・施設の行動のうち今は宣言できないもの（一覧の名前 → 理由。ジルダが足りないなど）。
/// unavailableDetails は、そのうち中身も読めるもの（一覧の名前 → 納品できないクエストの全文）。
/// unavailableRates は、そのうち交換に適用されたレート（一覧の名前 → レート）。
/// foodSets はレシピ不要の食事セット効果の全部（今は選べないものも、理由つきで入る）。
/// gatherLeft は今日の採取の残り回数（サーバーが数えていなければ null）。gatherLimit は1日の採取回数の上限。
class AdventureChoices {
  const AdventureChoices({
    required this.choices,
    this.message = '',
    this.unavailable = const {},
    this.unavailableDetails = const {},
    this.unavailableRates = const {},
    this.foodSets = const [],
    this.gatherLeft,
    this.gatherLimit = defaultGatherLimit,
    this.fallen,
  });

  /// 《戦闘不能》《発狂》で行動できないとき。行動できるなら null。
  final FallenState? fallen;

  final List<AdventureDeclaration> choices;
  final String message;
  final Map<String, String> unavailable;
  final Map<String, String> unavailableDetails;
  final Map<String, ExchangeRate> unavailableRates;
  final List<FoodSet> foodSets;
  final int? gatherLeft;
  final int gatherLimit;

  /// 交換 [label] に適用されたレート（今は宣言できないものも）。交換でなければ null。
  ExchangeRate? rateOf(String label) =>
      choices.where((c) => c.label == label).firstOrNull?.rate ??
      unavailableRates[label];

  /// クエスト [quest] の、まだ選んでいない特別報酬。
  List<AdventureChoice> rewardsOf(String quest) => [
    for (final c in choices)
      if (c.service == 'questClaim' && c.quest == quest)
        AdventureChoice(
          value: c.label,
          title: c.label.replaceFirst('クエスト報酬・$quest・', ''),
        ),
  ];
}

/// 1日の採取回数の上限（通常5回）。サーバーが上限を返さないときに使う。
const defaultGatherLimit = 5;

/// 宣言できること1つ。label は一覧の名前、area はエリア・施設の行動か。
/// ほかは宣言に要る入力（アプリが手元で集めてから、1回で宣言する）。
class AdventureDeclaration {
  const AdventureDeclaration({
    required this.label,
    this.area = false,
    this.oneShot = false,
    this.number = false,
    this.targets,
    this.dishes = const [],
    this.options = const [],
    this.rollChoices = 0,
    this.preview = '',
    this.detail = '',
    this.recipe = false,
    this.kind = 'skill',
    this.books = const [],
    this.service = '',
    this.maxQuantity = 1,
    this.quest = '',
    this.rate,
    this.held = '',
  });

  factory AdventureDeclaration.fromJson(Map<String, dynamic> json) =>
      AdventureDeclaration(
        label: json['label']?.toString() ?? '',
        area: json['area'] == true,
        oneShot: json['stepwise'] != true,
        number: json['number'] == true,
        targets: json['targets'] is Map<String, dynamic>
            ? AdventureNeed.fromJson(json['targets'] as Map<String, dynamic>)
            : null,
        dishes: [
          for (final d in json['dishes'] as List<dynamic>? ?? [])
            if (d is Map<String, dynamic>) AdventureNeed.fromJson(d),
        ],
        options: [
          for (final o in json['options'] as List<dynamic>? ?? [])
            if (o is Map<String, dynamic>) AdventureNeedChoice.fromJson(o),
        ],
        rollChoices: (json['rollChoices'] as num?)?.toInt() ?? 0,
        preview: json['preview']?.toString() ?? '',
        detail: json['detail']?.toString() ?? '',
        recipe: json['recipe'] == true,
        kind: json['kind']?.toString() ?? 'skill',
        service: json['service']?.toString() ?? '',
        maxQuantity: (json['maxQuantity'] as num?)?.toInt() ?? 1,
        quest: json['quest']?.toString() ?? '',
        rate: ExchangeRate.fromJson(json['rate']),
        held: json['held']?.toString() ?? '',
        books: [for (final b in json['books'] as List<dynamic>? ?? []) '$b'],
      );

  final String label;
  final bool area;

  /// エリアの行動の中身の種類（shop なら、買う数を選べる）。
  final String service;

  /// まとめて宣言できる数（クエストの受注。1なら聞かない）。
  final int maxQuantity;

  /// クエストの宣言なら、その名前。
  final String quest;

  /// 適用された交換のレート。交換でなければ null。
  final ExchangeRate? rate;

  /// 支払うもの（購入・交換なら入手するものも）の、今持っている数（数を選ぶ窓に出す）。支払いが無ければ空。
  final String held;

  /// 1回で宣言できるか（できなければ ?dec 行動名 で、Bot の案内に答えながら宣言する）。
  final bool oneShot;

  /// GMまたはエリア指定の目標値を入れてもらう。
  final bool number;

  /// 選んでもらう対象。要らなければ null。
  final AdventureNeed? targets;

  /// 選んでもらう料理（区分ごと）。
  final List<AdventureNeed> dishes;

  /// 選んでもらう使用方法（2つ以上のときだけ）。
  final List<AdventureNeedChoice> options;

  /// 「N回振って選ぶ」の回数（できなければ 0）。
  final int rollChoices;

  /// 宣言の窓に出す文章（スキルと処理予定）。
  final String preview;

  /// 宣言の窓で、文章とは別の囲みに出すもの（納品するクエストの全文）。無ければ空。
  final String detail;

  /// レシピと素材を選んでから宣言するもの（製作）。
  /// 入力はサーバーに聞きながら集め、確認の文章を受け取ってから宣言する。
  final bool recipe;

  /// 種類：skill（スキルなど）・item（持っているアイテムの使用）・recipe（レシピを使う製作）。
  final String kind;

  /// 使えるレシピ書の名前（製作だけ）。
  final List<String> books;
}

/// 宣言に要る入力。kind は number・targets・dish・option・rollMode・rollPick・recipeBook・recipe・material。
class AdventureNeed {
  const AdventureNeed({
    required this.kind,
    required this.title,
    this.choices = const [],
    this.max = 1,
    this.freeText = false,
    this.category = '',
    this.detail = '',
  });

  factory AdventureNeed.fromJson(Map<String, dynamic> json) => AdventureNeed(
    kind: json['kind']?.toString() ?? '',
    title: json['title']?.toString() ?? '',
    choices: [
      for (final c in json['choices'] as List<dynamic>? ?? [])
        if (c is Map<String, dynamic>) AdventureNeedChoice.fromJson(c),
    ],
    max: (json['max'] as num?)?.toInt() ?? 1,
    freeText: json['freeText'] == true,
    category: json['category']?.toString() ?? '',
    detail: json['detail']?.toString() ?? '',
  );

  final String kind;
  final String title;
  final List<AdventureNeedChoice> choices;

  /// 選べる数の上限（対象）。
  final int max;

  /// 名前を書いて指定してもよい（調べる物・場所など）。
  final bool freeText;

  /// 料理の区分。
  final String category;

  /// 選ぶあいだ、窓に出しておく文章（納品するクエストの全文）。無ければ空。
  final String detail;
}

class AdventureNeedChoice {
  const AdventureNeedChoice({required this.value, required this.label});

  factory AdventureNeedChoice.fromJson(Map<String, dynamic> json) =>
      AdventureNeedChoice(
        value: json['value']?.toString() ?? '',
        label: json['label']?.toString() ?? '',
      );

  final String value;
  final String label;
}

/// 1回の宣言。label のほかは、集めた入力（要らなければ null）。
class AdventureDeclareRequest {
  AdventureDeclareRequest(this.label);

  final String label;
  num? difficulty;
  List<String>? targets;
  String? targetText;
  int? option;
  final List<String> dishes = [];
  bool? chooseRoll;
  int? rollPick;

  /// 購入する数・受注する数（省略は1）。
  int? quantity;

  /// 続けて宣言する回数（[preview] だけ。確認に出す予定の数を、その回数分にする）。
  int? times;

  /// 選んだレシピ書（製作だけ）。
  String? book;

  /// 選んだレシピ（製作だけ）。
  String? recipe;

  /// 選んだ素材（製作だけ。先頭から順）。
  List<String>? materials;

  /// 売るもの（所有品の名前 → 数。販売だけ）。
  Map<String, int>? sales;

  /// true なら宣言せず、確認に出す文章だけを受け取る。
  bool? preview;

  /// 窓で選んだ答えを入れる。
  void answer(AdventureNeed need, AdventureAnswer answer) {
    switch (need.kind) {
      case 'number':
        difficulty = num.tryParse(answer.values.firstOrNull ?? '');
      case 'targets':
        if (answer.text != null) {
          targetText = answer.text;
          targets = null;
        } else {
          targets = answer.values;
          targetText = null;
        }
      case 'dish':
        final prefix = '${need.category}・';
        dishes
          ..removeWhere((d) => d.startsWith(prefix))
          ..addAll(answer.values);
      case 'option':
        option = int.tryParse(answer.values.firstOrNull ?? '');
      case 'rollMode':
        chooseRoll = answer.values.firstOrNull == 'choose';
      case 'rollPick':
        rollPick = int.tryParse(answer.values.firstOrNull ?? '');
      case 'recipeBook':
        book = answer.values.firstOrNull;
        recipe = null;
        materials = null;
      case 'recipe':
        // レシピを選び直したら、素材も選び直す
        recipe = answer.values.firstOrNull;
        materials = null;
      case 'material':
        // 値は、ここまでに決まった素材と合わせた全部（改行で分けてある）
        materials = (answer.values.firstOrNull ?? '').split('\n');
    }
  }

  Map<String, Object?> toJson() => {
    'label': label,
    'difficulty': ?difficulty,
    'targets': ?targets,
    'targetText': ?targetText,
    'option': ?option,
    if (dishes.isNotEmpty) 'dishes': dishes,
    'chooseRoll': ?chooseRoll,
    'rollPick': ?rollPick,
    'quantity': ?quantity,
    'times': ?times,
    'book': ?book,
    'recipe': ?recipe,
    'materials': ?materials,
    'sales': ?sales,
    'preview': ?preview,
  };
}

/// 窓で選んだ答え。values は選んだ値、text は書いた名前（対象を名前で指定したとき）。
class AdventureAnswer {
  const AdventureAnswer(this.values, {this.text});

  final List<String> values;
  final String? text;
}

/// 宣言の結果。status は done・need・stepwise・confirm（確認に出す文章が message）・error。
class AdventureDeclareOutcome {
  const AdventureDeclareOutcome({
    required this.status,
    this.message = '',
    this.log = const [],
    this.records = const [],
    this.resultId = '',
    this.once = false,
    this.detail = '',
    this.need,
    this.run,
  });

  factory AdventureDeclareOutcome.fromJson(Map<String, dynamic> json) =>
      AdventureDeclareOutcome(
        status: json['status']?.toString() ?? 'error',
        message: appText(json['message']?.toString() ?? ''),
        log: [
          for (final l in json['log'] as List<dynamic>? ?? [])
            appText(l.toString()),
        ],
        records: [
          for (final r in json['records'] as List<dynamic>? ?? [])
            appText(r.toString()),
        ],
        resultId: json['resultId']?.toString() ?? '',
        once: json['once'] == true,
        detail: json['detail']?.toString() ?? '',
        need: json['need'] is Map<String, dynamic>
            ? AdventureNeed.fromJson(json['need'] as Map<String, dynamic>)
            : null,
        run: BattleRun.fromJson(json['run']),
      );

  /// 進行ロールで進んだところ（戦闘の画面で1回ずつ見せる）。ほかの宣言なら null。
  final BattleRun? run;

  final String status;
  final String message;
  final List<String> log;

  /// データベースに記録した内容（HP などの増減・消費・支払いと、入手を記録した ?stg・?coin の表示）。
  final List<String> records;

  /// 結果の番号（冒険の状態の result.id と同じ。同じ結果を2回見せないために使う）。
  final String resultId;

  /// 1日に1回までの宣言か（食事セット効果）。続ける回数を聞かない。
  final bool once;

  /// 確認の文章（message）とは別の囲みに出すもの（納品するクエストの全文）。無ければ空。
  final String detail;
  final AdventureNeed? need;

  /// 処理済みの結果（結果の窓に出す）。
  AdventureResult get result =>
      AdventureResult(id: resultId, log: log, records: records);
}
