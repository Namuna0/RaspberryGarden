import 'package:flutter/material.dart';

/// Discord の発言の一部。通常の文章か、コードブロック（``` で囲んだ等幅の欄）。
sealed class DiscordPart {
  const DiscordPart(this.text);

  final String text;
}

/// 通常の文章。
class DiscordTextPart extends DiscordPart {
  const DiscordTextPart(super.text);
}

/// コードブロック（囲みの ``` と言語名は外した中身）。
class DiscordCodePart extends DiscordPart {
  const DiscordCodePart(super.text);
}

final _languageLine = RegExp(r'^[A-Za-z0-9_+.-]*$');

/// 発言を、コードブロックと通常の文章に分ける。Discord と同じく ``` の囲みは見せず、
/// 囲みの最初の行に言語名（none など）があれば外す。閉じていない ``` はそのまま文章として残す。
List<DiscordPart> splitDiscordCodeBlocks(String text) {
  final parts = <DiscordPart>[];
  var rest = text.replaceAll('\r\n', '\n');

  void addText(String value) {
    final trimmed = value.replaceAll(RegExp(r'^\n+|\n+$'), '');
    if (trimmed.isNotEmpty) parts.add(DiscordTextPart(trimmed));
  }

  while (true) {
    final open = rest.indexOf('```');
    if (open < 0) {
      addText(rest);
      break;
    }
    addText(rest.substring(0, open));
    final afterOpen = rest.substring(open + 3);
    final close = afterOpen.indexOf('```');
    if (close < 0) {
      addText(rest.substring(open));
      break;
    }
    var code = afterOpen.substring(0, close);
    final newline = code.indexOf('\n');
    if (newline >= 0 && _languageLine.hasMatch(code.substring(0, newline).trim())) {
      code = code.substring(newline + 1);
    }
    code = code.replaceAll(RegExp(r'^\n+|\n+$'), '');
    if (code.isNotEmpty) parts.add(DiscordCodePart(code));
    rest = afterOpen.substring(close + 3);
  }
  return parts;
}

/// コピー用の文章。コードブロックは囲みを外した中身にする。
String plainDiscordText(String text) =>
    splitDiscordCodeBlocks(text).map((part) => part.text).join('\n');

final _inline = RegExp(r'\*\*(.+?)\*\*|`([^`\n]+)`');

/// 通常の文章の中の **太字** と `コード` を、見た目に直す。
TextSpan discordInlineSpan(String text, TextStyle style, {Color? codeColor}) {
  final spans = <InlineSpan>[];
  var last = 0;
  for (final m in _inline.allMatches(text)) {
    if (m.start > last) spans.add(TextSpan(text: text.substring(last, m.start)));
    if (m.group(1) != null) {
      spans.add(TextSpan(text: m.group(1), style: const TextStyle(fontWeight: FontWeight.bold)));
    } else {
      spans.add(TextSpan(
        text: m.group(2),
        style: TextStyle(fontFamily: 'monospace', backgroundColor: codeColor),
      ));
    }
    last = m.end;
  }
  if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
  return TextSpan(style: style, children: spans);
}

final _mention = RegExp(r'<@[!&]?\d+>\s*');

/// Discord 向けの宛先（<@123>・<@&123>）を外す。アプリでは宛先の番号を見せない。
String withoutMentions(String text) => text.replaceAll(_mention, '');
