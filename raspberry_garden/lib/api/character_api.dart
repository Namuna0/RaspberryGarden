import '../models/activity_state.dart';
import '../models/character.dart';
import '../models/character_growth.dart';
import '../models/farm_record.dart';
import '../models/skill_learning.dart';
import '../models/pending_gain.dart';
import 'api_client.dart';

/// キャラクターの確認・ログイン・表示。チャットは使わず、アプリから直接呼ぶ。
class CharacterApi {
  const CharacterApi(this._api);

  final ApiClient _api;

  Future<CurrentCharacter> current({required String me}) async {
    final data =
        await _api.get('/api/character/current', query: {'me': me})
            as Map<String, dynamic>;
    return CurrentCharacter.fromJson(data);
  }

  /// 精霊石の数（所有品の全ページの合計）。
  Future<int> spiritStones({required String me}) async {
    final data =
        await _api.get('/api/character/spiritstones', query: {'me': me})
            as Map<String, dynamic>;
    return (data['count'] as num?)?.toInt() ?? 0;
  }

  /// キャラクター名でログインし、ログインしたキャラクターの名前を返す。
  /// パスワードのあるキャラクターは [password] が要る（無ければ ApiException の data に passwordRequired: true）。
  Future<String> login({
    required String appUserId,
    required String name,
    String password = '',
  }) async {
    final data =
        await _api.post('/api/character/login', {
              'appUserId': appUserId,
              'name': name,
              if (password.isNotEmpty) 'password': password,
            }, switchesCharacter: true)
            as Map<String, dynamic>;
    return data['name']?.toString() ?? name;
  }

  /// この端末をログアウトする。キャラクターのデータは変わらない。
  Future<void> logout({required String appUserId}) async {
    await _api.post('/api/character/logout', {
      'appUserId': appUserId,
    }, switchesCharacter: true);
  }

  /// ログイン中のキャラクターに、もうパスワードがあるか。
  Future<bool> hasPassword({required String me}) async {
    final data =
        await _api.get('/api/character/password', query: {'me': me})
            as Map<String, dynamic>;
    return data['hasPassword'] == true;
  }

  /// ログイン中のキャラクターのパスワードを決める・変える。[current] は、もうパスワードがあるときだけ要る。
  Future<void> setPassword({
    required String appUserId,
    required String next,
    String current = '',
  }) async {
    await _api.post('/api/character/password', {
      'appUserId': appUserId,
      'new': next,
      if (current.isNotEmpty) 'current': current,
    });
  }

  /// 顔アイコンを保存する（url が空なら消す）。保存した URL（消したら null）を返す。チャットには何も出ない。
  Future<String?> setIcon({
    required String appUserId,
    required String url,
  }) async {
    final data =
        await _api.post('/api/character/icon', {
              'appUserId': appUserId,
              'url': url,
            })
            as Map<String, dynamic>;
    final saved = data['iconUrl'];
    return saved is String && saved.isNotEmpty ? saved : null;
  }

  /// 記録待ちの入手を、選んだ記録先（所有品のリスト。硬貨は「所持金」も）に記録する。
  /// サーバーがチャットの ?stg リスト名 アイテム名 個数 と同じ処理で記録し、その表示を返す。
  Future<GainRecordOutcome> recordGain({
    required String appUserId,
    required String item,
    required String list,
  }) async {
    final data =
        await _api.post('/api/character/gain', {
              'appUserId': appUserId,
              'item': item,
              'list': list,
            })
            as Map<String, dynamic>;
    return GainRecordOutcome.fromJson(data);
  }

  /// 記録待ちの入手を、Discord で手動で記録済みとして記録待ちから外す（データベースは変えない）。
  Future<GainRecordOutcome> dismissGain({
    required String appUserId,
    required String item,
  }) async {
    final data =
        await _api.post('/api/character/gain/dismiss', {
              'appUserId': appUserId,
              'item': item,
            })
            as Map<String, dynamic>;
    return GainRecordOutcome.fromJson(data);
  }

  /// 成長点（獲得・割り振り・残り）と、能力値ごとの成長。
  Future<CharacterGrowth> growth({required String me}) async {
    final data =
        await _api.get('/api/character/growth', query: {'me': me})
            as Map<String, dynamic>;
    return CharacterGrowth.fromJson(data);
  }

  /// 成長点を割り振る（能力値のコードと、足す点）。サーバーが既存の ?set vit などで成長だけを増やす。振り戻せない。
  Future<CharacterRunResult> allocateGrowth({
    required String appUserId,
    required Map<String, int> points,
  }) async {
    final data =
        await _api.post('/api/character/growth', {
              'appUserId': appUserId,
              'points': points,
            })
            as Map<String, dynamic>;
    return CharacterRunResult.fromJson(data);
  }

  /// 装備の欄（右手・左手・頭…）に装備を付ける（item が空なら外す）。装備部位のとおりに、サーバーが欄を決めて ?set eqp で記録する。
  Future<CharacterRunResult> equip({
    required String appUserId,
    required String slot,
    required String item,
  }) async {
    final data =
        await _api.post('/api/character/equip', {
              'appUserId': appUserId,
              'slot': slot,
              'item': item,
            })
            as Map<String, dynamic>;
    return CharacterRunResult.fromJson(data);
  }

  /// 決意を消費して習得できるスキル・クラスの一覧と、今の決意。
  Future<SkillLearning> learnableSkills({required String me}) async =>
      SkillLearning.fromJson(
        await _api.get('/api/character/skills', query: {'me': me})
            as Map<String, dynamic>,
      );

  /// スキルかクラスを習得する。画面に出していた決意も送り、今の値と違えばサーバーが断る。
  Future<CharacterRunResult> learn({
    required String appUserId,
    required LearnEntry entry,
  }) async => CharacterRunResult.fromJson(
    await _api.post('/api/character/skills', {
          'appUserId': appUserId,
          entry.isClass ? 'class' : 'skill': entry.name,
          'cost': entry.cost,
        })
        as Map<String, dynamic>,
  );

  /// 設定クラスを付け外しする。サーバーが ?add sta 設定クラス・?remove sta 設定クラス と、
  /// 能力値のクラスの値・能力値B・最大値の反映を既存のコマンドで行い、その表示を返す。
  Future<CharacterRunResult> appliedClass({
    required String appUserId,
    required String name,
    required bool add,
  }) async {
    final data =
        await _api.post('/api/character/applied-class', {
              'appUserId': appUserId,
              'name': name,
              'add': add,
            })
            as Map<String, dynamic>;
    return CharacterRunResult.fromJson(data);
  }

  /// 農地記録（農地ごとの納屋・設置アイテム・敷地・栽培スペース・養牧スペース）。
  Future<FarmRecords> farmRecords({required String me}) async {
    final data =
        await _api.get('/api/character/farm', query: {'me': me})
            as Map<String, dynamic>;
    return FarmRecords.fromJson(data);
  }

  /// 受注中のクエストと、記録を読めない理由（読めたら空）。
  Future<({List<AcceptedQuest> quests, String message})> acceptedQuests({
    required String me,
  }) async {
    final data =
        await _api.get('/api/character/quests', query: {'me': me})
            as Map<String, dynamic>;
    return (
      quests: [
        for (final q in data['quests'] as List<dynamic>? ?? [])
          AcceptedQuest.fromJson(q as Map<String, dynamic>),
      ],
      message: data['message']?.toString() ?? '',
    );
  }

  /// 装備の設定（?set eqppage など）を送る。結果の案内はいつものチャットに出る。
  Future<void> command({
    required String message,
    required String appUserId,
  }) async {
    await _api.post('/api/character/command', {
      'message': message,
      'appUserId': appUserId,
    });
  }

  /// path（/api/character/status など）の文章。page は所有品のページ（省略時は今のページ）。
  Future<CharacterText> text({
    required String path,
    required String me,
    int? page,
  }) async {
    final data =
        await _api.get(
              path,
              query: {'me': me, if (page != null) 'page': '$page'},
            )
            as Map<String, dynamic>;
    return CharacterText.fromJson(data);
  }
}
