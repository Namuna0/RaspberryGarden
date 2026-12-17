import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/character_status_edit.dart';

/// ボットの ?show sta と同じ形の文章（一部）。
const statusSample =
    '●基本\n【名前】戦士テスト\n【種族】エルフ\n【性別】女性\n'
    '【ライフパス】ブルジョワ, 予言の子\n【バースプレイス】マーゼランド王国\n'
    '●能力値\n【生命】66((基礎60+成長0+ライフパス0+クラス0+称号0)×種族1.1)\n'
    '【精神】70((基礎60+成長-2+ライフパス5+クラス3+称号4)×種族1)\n'
    '●属性値\n【火属性】50((基礎50+称号0)×種族1)\n【闇属性】-3((基礎-3+称号0)×種族1.5)\n'
    '●リソース\n【HP最大値】660(660×1+0)\n【SP最大値】66(66×1+0)\n'
    '【SAN最大値】726(660×1.1+0)\n【MP最大値】43(33×1+10)\n'
    '●成長\n【レベル】1\n【経験値】30\n【決意】-4\n'
    '●習得称号\n女神ウタレアの加護\n●習得クラス\nウォーリア, 一般\n●設定クラス\nウォーリア\n'
    '●習得特性\n●習得スキル\nスラッシュ, パリィ, 突撃\n'
    '●ディスティニースパイク\n予言の子2nd, スラッシュ3rd, パリィ3th, 突撃5th\n';

void main() {
  test('基本・能力値・属性値・リソース倍率を、内訳のまま読む', () {
    expect(readBasicParts(statusSample), [
      'エルフ',
      '女性',
      'ブルジョワ',
      '予言の子',
      'マーゼランド王国',
    ]);
    expect(readAbilityParts(readStatusValue(statusSample, '生命')!), [
      '60',
      '0',
      '0',
      '0',
      '0',
      '1.1',
    ]);
    expect(readAbilityParts(readStatusValue(statusSample, '精神')!), [
      '60',
      '-2',
      '5',
      '3',
      '4',
      '1',
    ]);
    expect(readElementParts(readStatusValue(statusSample, '闇属性')!), [
      '-3',
      '0',
      '1.5',
    ]);
    expect(readResourceRates(statusSample), [
      '1', '1', '1.1', '1', //
      '0', '0', '0', '10',
    ]);
    expect(readLeadingInt(readStatusValue(statusSample, '決意')!), -4);
    expect(readLeadingInt('50/50'), 50);
    expect(statusAbilityCode('感知'), 'sns');
    expect(statusElementCode('電属性'), 'electric');
    expect(statusAbilityCode('火属性'), isNull);
  });

  test('ディスティニースパイクの表示（2nd・3rd・3th…）から個数を読む', () {
    expect(readSpikeEntry('予言の子2nd'), (name: '予言の子', count: 1));
    expect(readSpikeEntry('スラッシュ3rd'), (name: 'スラッシュ', count: 2));
    expect(readSpikeEntry('パリィ3th'), (name: 'パリィ', count: 3));
    expect(readSpikeEntry('突撃5th'), (name: '突撃', count: 5));
    expect(readSpikeEntry('突撃'), isNull);
  });

  test('既存のコマンドの文章を作る', () {
    expect(
      basicCommand(['エルフ', '女性', 'ブルジョワ', '勤勉', 'マーゼランド王国']),
      '?set sta エルフ 女性 ブルジョワ 勤勉 マーゼランド王国',
    );
    expect(
      abilityCommand('vit', ['60', '5', '0', '0', '0', '1.1']),
      '?set vit 60 5 0 0 0 1.1',
    );
    expect(elementCommand('fire', ['50', '2', '1']), '?set fire 50 2 1');
    expect(
      resourceRateCommand(['1', '1', '1.1', '1', '0', '0', '0', '10']),
      '?set resrate 1 1 1.1 1 0 0 0 10',
    );
    expect(deltaCommand('?exp', 30, 25), '?exp -5');
    expect(deltaCommand('?level', 1, 3), '?level 2');
    expect(
      statusListCommand('習得スキル', '突撃', add: false),
      '?remove sta 習得スキル 突撃',
    );
    expect(spikeCommand('突撃', -5), '?sta ディスティニースパイク 突撃 -5');
  });
}
