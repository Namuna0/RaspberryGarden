import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/utils/discord_text.dart';

void main() {
  test('アプリに出す文章には、宛先・キャラクター名の行・行の頭の >> を付けない', () {
    expect(appText('【Raspberry Garden】 ゾルファ\n>> 使用するスキルを選択してください。'), '使用するスキルを選択してください。');
    expect(appText('<@123>\n>> 対象を選択してください。'), '対象を選択してください。');
    expect(
      appText('【Raspberry Garden】 ✥チルピッピAの《つつく》に対するカウンター宣言\n>> 選択してください。'),
      '✥チルピッピAの《つつく》に対するカウンター宣言\n選択してください。',
    );
    expect(appText('<@1> 参加者を集めています\n>> お待ちください。'), '参加者を集めています\nお待ちください。');
    expect(appText('達成値 60 >> 目標値 40\n>>> 引用'), '達成値 60 >> 目標値 40\n>>> 引用');
    expect(appSpeaker('【Raspberry Garden】ゾルファ'), 'ゾルファ');
    expect(appSpeaker('【Raspberry Garden】'), 'Raspberry Garden');
    expect(appSpeaker('ルナ'), 'ルナ');
  });

  test('コードブロックのない文章は、そのまま一つの文章になる', () {
    final parts = splitDiscordCodeBlocks('こんにちは\n今日もよろしく');

    expect(parts, hasLength(1));
    expect(parts.single, isA<DiscordTextPart>());
    expect(parts.single.text, 'こんにちは\n今日もよろしく');
  });

  test('言語名（none）つきの囲みは、囲みと言語名を外したコードブロックになる', () {
    final parts = splitDiscordCodeBlocks('装備です\n```none\n【右手】鉄剣\n```\n以上');

    expect(parts, hasLength(3));
    expect(parts[0], isA<DiscordTextPart>());
    expect(parts[0].text, '装備です');
    expect(parts[1], isA<DiscordCodePart>());
    expect(parts[1].text, '【右手】鉄剣');
    expect(parts[2], isA<DiscordTextPart>());
    expect(parts[2].text, '以上');
  });

  test('言語名のない囲みは、中身の行をそのまま残す', () {
    final parts = splitDiscordCodeBlocks('```\nA\nB\n```');

    expect(parts, hasLength(1));
    expect(parts.single, isA<DiscordCodePart>());
    expect(parts.single.text, 'A\nB');
  });

  test('閉じていない ``` は、囲みとして扱わずそのまま文章に残す', () {
    final parts = splitDiscordCodeBlocks('```none\n途中まで');

    expect(parts, hasLength(1));
    expect(parts.single, isA<DiscordTextPart>());
    expect(parts.single.text, '```none\n途中まで');
  });

  test('コピー用の文章は、囲みを外した中身になる', () {
    expect(
      plainDiscordText('前\n```none\n✥ページ1\n●装備\n```\n後'),
      '前\n✥ページ1\n●装備\n後',
    );
  });

  test('通常の文章の中の **太字** と `コード` は、見た目を変えて続ける', () {
    const base = TextStyle(fontSize: 13);
    final span = discordInlineSpan('**太字**と`コード`', base);

    expect(span.toPlainText(), '太字とコード');
    final children = span.children!.cast<TextSpan>();
    expect(children, hasLength(3));
    expect(children[0].text, '太字');
    expect(children[0].style?.fontWeight, FontWeight.bold);
    expect(children[1].text, 'と');
    expect(children[2].text, 'コード');
    expect(children[2].style?.fontFamily, 'monospace');
  });
}
