import 'package:flutter/material.dart';

import '../../api/api_client.dart';
import '../../session/app_session.dart';
import '../../theme/app_theme.dart';
import '../garden_popup.dart';

/// 顔アイコンの URL の長さの上限（Bot と同じ）。
const characterIconMaxLength = 500;

/// 顔アイコンが決まっていない（または読めない）プレイヤーに出す絵。
const defaultCharacterIconUrl =
    'https://pub-4017f1c1663145c19038f1fb2b0f1c26.r2.dev/other/raspberry.png';

/// 顔アイコンの絵。[url] が無い・読めないときは [defaultCharacterIconUrl]、それも読めなければ [fallback]。
Widget characterIconImage(String? url, Widget fallback) {
  final image = url?.trim() ?? '';
  final defaultIcon = Image.network(
    defaultCharacterIconUrl,
    key: const ValueKey(defaultCharacterIconUrl),
    fit: BoxFit.cover,
    // Web 版：外部の画像が読み込みを許可していなくても、<img> で出す
    webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
    frameBuilder: (context, child, frame, synchronous) =>
        frame == null && !synchronous ? fallback : child,
    errorBuilder: (_, _, _) => fallback,
  );
  if (image.isEmpty ||
      !isCharacterIconUrl(image) ||
      isDiscordDefaultAvatarUrl(image)) {
    return defaultIcon;
  }
  return Image.network(
    image,
    key: ValueKey(image),
    fit: BoxFit.cover,
    webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
    errorBuilder: (_, _, _) => defaultIcon,
  );
}

/// 顔アイコンに使える URL か（https で始まり、空白が無く、長すぎない）。空はアイコン無しとして使える。
/// Discord の既定のアイコン（アイコンを設定していないメンバーの絵）の URL か。そのときは [defaultCharacterIconUrl] を出す。
bool isDiscordDefaultAvatarUrl(String url) =>
    url.contains('/embed/avatars/');

bool isCharacterIconUrl(String text) {
  final url = text.trim();
  if (url.isEmpty) return true;
  if (url.length > characterIconMaxLength || url.contains(RegExp(r'\s'))) {
    return false;
  }
  final uri = Uri.tryParse(url);
  return uri != null && uri.scheme == 'https' && uri.host.contains('.');
}

/// キャラクターの丸い顔アイコン。画像が無い・読めないときは決まった絵（それも読めなければ名前の頭文字）を出す。
class CharacterAvatar extends StatelessWidget {
  const CharacterAvatar({
    super.key,
    required this.name,
    this.url,
    this.size = 56,
  });

  final String name;
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final fallback = Center(
      child: Text(
        trimmed.isEmpty ? '？' : trimmed.characters.first,
        style: TextStyle(
          color: AppColors.onAccent,
          fontWeight: FontWeight.bold,
          fontSize: size * 0.4,
        ),
      ),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppColors.gradient,
        boxShadow: [
          BoxShadow(
            color: AppColors.raspberry.withValues(alpha: 0.18),
            blurRadius: 6,
          ),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox.expand(child: characterIconImage(url, fallback)),
    );
  }
}

/// 顔アイコンの URL を入れる欄。入れた URL の見た目をすぐ横に出す。
class CharacterIconField extends StatelessWidget {
  const CharacterIconField({
    super.key,
    required this.controller,
    required this.name,
    this.onChanged,
  });

  final TextEditingController controller;
  final String name;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final ok = isCharacterIconUrl(value.text);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CharacterAvatar(name: name, url: ok ? value.text : null),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: controller,
                keyboardType: TextInputType.url,
                autocorrect: false,
                onChanged: onChanged,
                decoration: InputDecoration(
                  hintText: 'https:// で始まる画像の URL',
                  isDense: true,
                  filled: true,
                  fillColor: AppColors.cream,
                  hintStyle: TextStyle(color: AppColors.inkSoft),
                  errorText: ok ? null : 'https:// で始まる画像の URL（$characterIconMaxLength文字まで）を入れてください',
                  errorMaxLines: 2,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: AppColors.blush, width: 1.5),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: AppColors.raspberry,
                      width: 2,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// ログイン中のキャラクターの顔アイコン。「アイコンを変える」で URL を入れる窓を開き、保存する。
class CharacterIconCard extends StatefulWidget {
  const CharacterIconCard({super.key, required this.session});

  final AppSession session;

  @override
  State<CharacterIconCard> createState() => _CharacterIconCardState();
}

class _CharacterIconCardState extends State<CharacterIconCard> {
  String _name = '';
  String? _url;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final current = await widget.session.character.current(
        me: widget.session.userId,
      );
      if (!mounted) return;
      setState(() {
        _name = current.name ?? '';
        _url = current.iconUrl;
      });
    } catch (e) {
      debugPrint('character icon load error: $e');
    }
  }

  Future<void> _edit() async {
    final saved = await showModalBottomSheet<String?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _IconSheet(
        session: widget.session,
        name: _name,
        initial: _url ?? '',
      ),
    );
    // 窓は、保存できたときだけ新しい URL（消したら空）を返す
    if (saved != null && mounted) {
      setState(() => _url = saved.isEmpty ? null : saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: descriptionCard(radius: 18),
      child: Row(
        children: [
          CharacterAvatar(name: _name, url: _url),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '顔アイコン',
                  style: TextStyle(
                    color: AppColors.raspberry,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _url == null ? 'まだ設定していません' : 'チャットやバトルで使われます',
                  style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
                ),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: _edit,
            icon: const Icon(Icons.edit_rounded, size: 18),
            label: const Text('アイコンを変える'),
            style: TextButton.styleFrom(foregroundColor: AppColors.raspberry),
          ),
        ],
      ),
    );
  }
}

/// 顔アイコンの URL を入れて保存する窓。保存できたら新しい URL（消したら空）を返して閉じる。
class _IconSheet extends StatefulWidget {
  const _IconSheet({
    required this.session,
    required this.name,
    required this.initial,
  });

  final AppSession session;
  final String name;
  final String initial;

  @override
  State<_IconSheet> createState() => _IconSheetState();
}

class _IconSheetState extends State<_IconSheet> {
  late final _ctrl = TextEditingController(text: widget.initial);
  bool _saving = false;
  String? _notice;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _save(String url) async {
    if (_saving || !isCharacterIconUrl(url)) return;
    setState(() {
      _saving = true;
      _notice = null;
    });
    try {
      final saved = await widget.session.character.setIcon(
        appUserId: widget.session.userId,
        url: url.trim(),
      );
      if (mounted) Navigator.of(context).pop(saved ?? '');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _notice = e is ApiException
            ? e.message
            : failureText('保存できませんでした', e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: GardenPopup(
        margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '顔アイコンを変える',
              style: TextStyle(
                color: AppColors.ink,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '画像の URL（https://）を入れてください。Gyazo などのページの URL なら、保存するときに中の画像の URL に直します。チャット・冒険・バトルで、キャラクターの顔として出ます。',
              style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
            ),
            const SizedBox(height: 12),
            CharacterIconField(
              controller: _ctrl,
              name: widget.name,
              onChanged: (_) => setState(() => _notice = null),
            ),
            if (_notice != null) ...[
              const SizedBox(height: 8),
              Text(
                _notice!,
                style: TextStyle(color: AppColors.raspberry, fontSize: 12),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                if (widget.initial.isNotEmpty)
                  TextButton(
                    onPressed: _saving ? null : () => _save(''),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.danger,
                    ),
                    child: const Text('アイコンを消す'),
                  ),
                const Spacer(),
                TextButton(
                  onPressed: _saving ? null : () => Navigator.of(context).pop(),
                  child: const Text('やめる'),
                ),
                const SizedBox(width: 4),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _ctrl,
                  builder: (_, value, _) => FilledButton(
                    onPressed:
                        _saving ||
                            value.text.trim().isEmpty ||
                            !isCharacterIconUrl(value.text)
                        ? null
                        : () => _save(value.text),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.raspberry,
                    ),
                    child: Text(_saving ? '保存中…' : '保存する'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
