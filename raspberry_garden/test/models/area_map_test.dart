import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/area_map.dart';

void main() {
  test('エリア情報を読む（ピンの位置・キャラクター・自分の居場所）', () {
    final status = AreaMapStatus.fromJson({
      'groups': [
        {
          'name': 'アルゼーペン',
          'country': 'マーゼランド王国',
          'characters': ['アリア', 'ゾルファ'],
          'x': 0.25,
          'y': 0.5,
        },
        {
          'name': '王都マーセリード',
          'country': 'マーゼランド王国',
          'characters': [],
          'x': null,
          'y': null,
        },
        {
          'name': 'ベルドレナーク港',
          'country': 'シャナルヴァーナ神権帝国',
          'characters': ['ミナ'],
          'x': 1,
          'y': 0,
        },
      ],
      'me': 'ゾルファ',
      'myGroup': 'アルゼーペン',
      'canEdit': true,
    });

    expect(status.groups, hasLength(3));
    expect(status.groups.first.placed, isTrue);
    expect(status.groups.first.x, 0.25);
    expect(status.groups[1].placed, isFalse);
    expect(status.groups[2].x, 1.0);
    expect(status.me, 'ゾルファ');
    expect(status.myGroup, 'アルゼーペン');
    expect(status.canEdit, isTrue);
    expect([for (final g in status.occupied) g.name], ['アルゼーペン', 'ベルドレナーク港']);
    expect(status.byCountry(status.groups).keys, ['マーゼランド王国', 'シャナルヴァーナ神権帝国']);
  });

  test('ログインしていないときも読める', () {
    final status = AreaMapStatus.fromJson({'groups': []});
    expect(status.me, isNull);
    expect(status.canEdit, isFalse);
    expect(status.occupied, isEmpty);
  });
}
