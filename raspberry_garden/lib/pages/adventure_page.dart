import 'dart:async';

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/adventure_status.dart';
import '../models/battle_status.dart';
import '../models/discord_message.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../utils/discord_text.dart';
import '../widgets/battle/battle_field.dart';
import '../widgets/battle/battle_prompt_sheet.dart';
import '../widgets/character/character_login_form.dart';
import '../widgets/garden_page.dart';
import '../widgets/page_header.dart';

/// 冒険の画面。今いるエリアの絵と説明・施設を見せ、戦闘の外でできること（宿泊・お買い物・進行・採取・スキルなど）を宣言する。
/// 「できることを見る」で一覧（?dec）を開き、選ぶと宣言の確認や判定の窓が開く。結果は「できごと」に出す。
class AdventurePage extends StatefulWidget {
  const AdventurePage({
    super.key,
    required this.session,
    this.active = true,
    this.onOpenMenu,
    this.onOpenBattle,
  });

  final AppSession session;

  /// 表示されているか（IndexedStack で隠れている間は読み直さず、窓も開かない）。
  final bool active;

  /// 見出しのメニューボタンで、横のメニューを開く。
  final VoidCallback? onOpenMenu;

  /// バトルの画面へ移る（進行で遭遇したときなど）。
  final VoidCallback? onOpenBattle;

  @override
  State<AdventurePage> createState() => _AdventurePageState();
}

/// 窓に出す案内と、処理中か。
class _SheetShown {
  const _SheetShown(this.prompt, {this.busy = false});

  final BattlePrompt prompt;
  final bool busy;
}

class _AdventurePageState extends State<AdventurePage> {
  static const _interval = Duration(seconds: 2);

  /// 操作を送った直後と、少し後にもう一度読む（Bot の返事が遅れるため）。
  static const _afterSendDelay = Duration(milliseconds: 250);
  static const _settleDelay = Duration(milliseconds: 1500);

  /// 操作を送ったあと、Bot の返事（案内の変化）を待つ上限。
  static const _answerWait = Duration(seconds: 8);

  /// 操作を送ったあと、Bot の発言を「できごと」に拾うあいだ。
  static const _watchFor = Duration(seconds: 20);

  /// 「できごと」に残す数。
  static const _logLimit = 8;

  static final _epoch = DateTime.fromMillisecondsSinceEpoch(0);
  static final _mention = RegExp(r'<@[!&]?\d+>\s*');

  Timer? _timer;
  bool _refreshing = false;
  AdventureStatus? _status;
  String? _error;
  bool _needsLogin = false;

  bool _sending = false;
  String? _answeredKey;
  DateTime _answeredAt = _epoch;

  /// この時刻までは、Bot の発言を拾い、戦闘が始まったらバトルの画面へ移る。
  DateTime _watchUntil = _epoch;

  /// 操作を送る前からあった発言（これ以外の新しい発言を「できごと」に出す）。
  Set<DiscordMessage> _seen = {};
  final List<DiscordMessage> _log = [];

  bool _sheetOpen = false;
  BuildContext? _sheetContext;
  String? _shownKey;
  final ValueNotifier<_SheetShown?> _sheet = ValueNotifier<_SheetShown?>(null);

  @override
  void initState() {
    super.initState();
    if (widget.active) _refresh();
    _timer = Timer.periodic(_interval, (_) {
      if (widget.active) _refresh();
    });
  }

  @override
  void didUpdateWidget(covariant AdventurePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 表示に切り替わったら読み直す。隠れたら、開いている窓は閉じる（ほかの画面に重ねない）。
    if (widget.active && !oldWidget.active) {
      _shownKey = null;
      _refresh();
    }
    if (!widget.active && oldWidget.active) _closeSheet();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _sheet.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final status = await widget.session.adventure.status(
        me: widget.session.userId,
      );
      if (!mounted) return;
      final wasBattle = _status?.battle ?? false;
      setState(() {
        _status = status;
        _error = null;
        _needsLogin = false;
      });
      if (_answeredKey != null && status.prompt?.key != _answeredKey) {
        _answeredKey = null;
      }
      final watching = DateTime.now().isBefore(_watchUntil);
      // 自分の操作（進行など）で戦闘が始まったら、バトルの画面へ移る
      if (status.battle && !wasBattle && watching && widget.active) {
        _watchUntil = _epoch;
        _closeSheet();
        widget.onOpenBattle?.call();
      }
      _syncPrompt();
      if (watching) await _readLog();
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

  /// 送る前からあった発言を覚える。
  Future<void> _snapshotChat() async {
    try {
      final messages = await widget.session.chat.fetchMessages(
        me: widget.session.userId,
      );
      _seen = messages.toSet();
    } catch (e) {
      debugPrint('adventure chat snapshot error: $e');
    }
  }

  /// 送ったあとの Bot の発言（アプリから送ったものを除く）を「できごと」に足す。
  Future<void> _readLog() async {
    try {
      final messages = await widget.session.chat.fetchMessages(
        me: widget.session.userId,
      );
      if (!mounted) return;
      final fresh = [
        for (final m in messages)
          if (!m.isFromApp && !_seen.contains(m) && !_log.contains(m)) m,
      ];
      if (fresh.isEmpty) return;
      setState(() {
        _log.addAll(fresh);
        if (_log.length > _logLimit) {
          _log.removeRange(0, _log.length - _logLimit);
        }
      });
    } catch (e) {
      debugPrint('adventure chat error: $e');
    }
  }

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
    if (_sheetOpen) {
      if (prompt == null) {
        if (!processing) _closeSheet();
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
        prompt.key != _shownKey) {
      _shownKey = prompt.key;
      _openSheet();
    }
  }

  void _openSheet() {
    final prompt = _sheetPrompt;
    if (_sheetOpen || prompt == null) return;
    _sheetOpen = true;
    _sheet.value = _SheetShown(prompt, busy: _processing);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        _sheetContext = sheetContext;
        return ValueListenableBuilder<_SheetShown?>(
          valueListenable: _sheet,
          builder: (_, shown, _) {
            if (shown == null) return const SizedBox.shrink();
            return BattlePromptSheet(
              key: ValueKey(shown.prompt.key),
              prompt: shown.prompt,
              title: shown.prompt.heading,
              busy: shown.busy,
              onAnswer: _answer,
              onSendText: (text) => _send('?s $text'),
            );
          },
        );
      },
    ).whenComplete(() {
      _sheetOpen = false;
      _sheetContext = null;
    });
  }

  void _closeSheet() {
    final sheet = _sheetContext;
    _sheetContext = null;
    if (sheet != null && sheet.mounted) Navigator.of(sheet).pop();
  }

  /// 窓で選んだ操作。宣言（?y）は窓を閉じて「できごと」を見せる（次の案内があれば、また開く）。
  void _answer(String command) {
    if (command == '?y') _closeSheet();
    _send(command);
  }

  /// 宣言の操作を送る。操作の発言はチャットに出さず、Bot の返事を読み直して画面を更新する。
  Future<void> _send(String command) async {
    if (_sending) return;
    _sending = true;
    _answeredKey = _status?.prompt?.key;
    _answeredAt = DateTime.now();
    setState(() {});
    _syncPrompt();
    if (!DateTime.now().isBefore(_watchUntil)) await _snapshotChat();
    try {
      await widget.session.battle.command(
        command: command,
        appUserId: widget.session.userId,
      );
    } catch (e) {
      debugPrint('adventure send error: $e');
      _sending = false;
      _answeredKey = null;
      if (!mounted) return;
      setState(() {});
      _syncPrompt();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(failureText('送信に失敗しました', e))));
      return;
    }
    _watchUntil = DateTime.now().add(_watchFor);
    await Future<void>.delayed(_afterSendDelay);
    await _refresh();
    await Future<void>.delayed(_settleDelay);
    await _refresh();
    _sending = false;
    if (!mounted) return;
    setState(() {});
    _syncPrompt();
  }

  @override
  Widget build(BuildContext context) {
    return GardenPage(
      header: PageHeader(
        title: '冒険',
        icon: Icons.explore_rounded,
        onMenu: widget.onOpenMenu,
      ),
      body: _body(),
    );
  }

  Widget _body() {
    final status = _status;
    if (_needsLogin) {
      return ListView(
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          _Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _SectionTitle(
                  icon: Icons.favorite_rounded,
                  title: '冒険に出かけましょう',
                ),
                const SizedBox(height: 6),
                const Text(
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
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 20),
        children: [
          AreaHero(area: area, character: status.name),
          if (_error != null) ...[
            const SizedBox(height: 10),
            _ErrorCard(message: _error!, onRetry: _refresh),
          ],
          const SizedBox(height: 14),
          if (status.battle)
            _BattleBanner(onOpen: widget.onOpenBattle)
          else if (status.hasMenu && prompt!.forMe)
            _ChoiceMenu(
              prompt: prompt,
              busy: _processing,
              onChoose: (value) => _send('?s $value'),
              onCancel: () => _send('?n'),
            )
          else if (prompt != null && !prompt.forMe)
            _WaitingCard(prompt: prompt)
          else if (_sheetPrompt != null)
            _PendingCard(
              prompt: _sheetPrompt!,
              busy: _processing,
              onOpen: _openSheet,
            )
          else
            _ActionCard(
              town: area.town,
              busy: _processing,
              onStart: () => _send('?dec'),
            ),
          if (_log.isNotEmpty) ...[
            const SizedBox(height: 14),
            _LogCard(
              messages: _log,
              mention: _mention,
              onClear: () => setState(_log.clear),
            ),
          ],
          if (area.flavor.isNotEmpty) ...[
            const SizedBox(height: 14),
            _FlavorCard(text: area.flavor),
          ],
          if (area.facilities.isNotEmpty) ...[
            const SizedBox(height: 14),
            _FacilityList(facilities: area.facilities, town: area.town),
          ],
        ],
      ),
    );
  }
}

/// エリアの大きな絵。地方と「町」の印、エリアの名前を重ねる。
class AreaHero extends StatelessWidget {
  const AreaHero({super.key, required this.area, this.character = ''});

  final AdventureArea area;
  final String character;

  @override
  Widget build(BuildContext context) {
    final name = area.name.isEmpty ? '現在地が未登録です' : area.name;
    return Container(
      height: 232,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: [
          BoxShadow(
            color: AppColors.raspberry.withValues(alpha: 0.22),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          fit: StackFit.expand,
          children: [
            AreaPicture(area: area.name),
            // 下に向かって、ローズ色にとける
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0, 0.45, 1],
                  colors: [
                    Colors.white.withValues(alpha: 0.05),
                    AppColors.raspberry.withValues(alpha: 0.10),
                    AppColors.ink.withValues(alpha: 0.78),
                  ],
                ),
              ),
            ),
            const Positioned(top: 18, right: 22, child: _Sparkle(size: 18)),
            const Positioned(top: 46, right: 52, child: _Sparkle(size: 11)),
            const Positioned(top: 30, right: 82, child: _Sparkle(size: 8)),
            Positioned(
              top: 14,
              left: 14,
              right: 100,
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (area.region.isNotEmpty)
                    _HeroChip(icon: Icons.place_rounded, label: area.region),
                  if (area.name.isNotEmpty)
                    area.town
                        ? const _HeroChip(
                            icon: Icons.storefront_rounded,
                            label: '町',
                            filled: true,
                          )
                        : const _HeroChip(
                            icon: Icons.forest_rounded,
                            label: 'フィールド',
                          ),
                ],
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      height: 1.25,
                      shadows: [
                        Shadow(color: Color(0x996B3449), blurRadius: 10),
                      ],
                    ),
                  ),
                  if (character.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      '✿ $character が滞在中',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.92),
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        shadows: const [
                          Shadow(color: Color(0x996B3449), blurRadius: 6),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Sparkle extends StatelessWidget {
  const _Sparkle({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Icon(
    Icons.auto_awesome,
    size: size,
    color: Colors.white.withValues(alpha: 0.9),
    shadows: [
      Shadow(
        color: AppColors.raspberryLight.withValues(alpha: 0.9),
        blurRadius: 8,
      ),
    ],
  );
}

class _HeroChip extends StatelessWidget {
  const _HeroChip({
    required this.icon,
    required this.label,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final color = filled ? Colors.white : AppColors.raspberry;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        gradient: filled ? AppColors.gradient : null,
        color: filled ? null : Colors.white.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white, width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: filled ? Colors.white : AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
    decoration: glassCard(radius: 24),
    child: child,
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.icon,
    required this.title,
    this.color = AppColors.raspberry,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final Color color;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 17, color: color),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: AppColors.ink,
          ),
        ),
      ),
      ?trailing,
    ],
  );
}

/// 大きな苺色のボタン。
class _GradientButton extends StatelessWidget {
  const _GradientButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.busy = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    return Opacity(
      opacity: enabled || busy ? 1 : 0.5,
      child: Container(
        height: 54,
        decoration: BoxDecoration(
          gradient: AppColors.gradient,
          borderRadius: BorderRadius.circular(27),
          boxShadow: [
            BoxShadow(
              color: AppColors.raspberry.withValues(alpha: 0.35),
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
              child: busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, color: Colors.white, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          label,
                          style: const TextStyle(
                            color: Colors.white,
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

/// 宣言の一覧を開く欄。
class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.town,
    required this.busy,
    required this.onStart,
  });

  final bool town;
  final bool busy;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) => _Card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(
          icon: town ? Icons.storefront_rounded : Icons.hiking_rounded,
          title: town ? '町で過ごす' : '探索する',
        ),
        const SizedBox(height: 6),
        Text(
          town
              ? '宿に泊まる・お買い物・進行や採取など、今できることを選んで宣言します。'
              : '進行・採取・スキルなど、今できることを選んで宣言します。',
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.inkSoft,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 14),
        _GradientButton(
          label: 'できることを見る',
          icon: Icons.auto_awesome_rounded,
          busy: busy,
          onPressed: onStart,
        ),
      ],
    ),
  );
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
      AdventureChoiceKind.skill => (
        AppColors.raspberry,
        Icons.auto_awesome_rounded,
        '戦闘の外で使えるスキル',
      ),
    };

/// 宣言できる手段の一覧。種類（と施設）ごとにまとめて並べる。
class _ChoiceMenu extends StatelessWidget {
  const _ChoiceMenu({
    required this.prompt,
    required this.busy,
    required this.onChoose,
    required this.onCancel,
  });

  final BattlePrompt prompt;
  final bool busy;
  final ValueChanged<String> onChoose;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final groups = groupAdventureChoices(prompt.choices);
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionTitle(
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
                style: const TextStyle(fontSize: 11, color: AppColors.inkSoft),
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
    required this.choice,
    required this.color,
    required this.icon,
    required this.onTap,
  });

  final AdventureChoice choice;
  final Color color;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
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
                child: Text(
                  choice.title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.ink,
                  ),
                ),
              ),
              if (choice.price != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3D6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.toll_rounded,
                        size: 13,
                        color: Color(0xFFD9A021),
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '${choice.price} ジルダ',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFB07A12),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

/// 宣言の確認・判定の案内が届いていて、窓を閉じているとき。
class _PendingCard extends StatelessWidget {
  const _PendingCard({
    required this.prompt,
    required this.busy,
    required this.onOpen,
  });

  final BattlePrompt prompt;
  final bool busy;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => _Card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(icon: Icons.mail_rounded, title: prompt.heading),
        const SizedBox(height: 6),
        const Text(
          '宣言の続きが届いています。',
          style: TextStyle(fontSize: 13, color: AppColors.inkSoft),
        ),
        const SizedBox(height: 12),
        _GradientButton(
          label: '続きを開く',
          icon: Icons.open_in_full_rounded,
          busy: busy,
          onPressed: onOpen,
        ),
      ],
    ),
  );
}

/// ほかの人の宣言の途中。
class _WaitingCard extends StatelessWidget {
  const _WaitingCard({required this.prompt});

  final BattlePrompt prompt;

  @override
  Widget build(BuildContext context) => const _Card(
    child: Row(
      children: [
        SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        SizedBox(width: 12),
        Expanded(
          child: Text(
            'ほかの方が宣言しています。終わるまで少しお待ちください。',
            style: TextStyle(fontSize: 13, color: AppColors.inkSoft),
          ),
        ),
      ],
    ),
  );
}

/// 戦闘の画面が開いているとき。
class _BattleBanner extends StatelessWidget {
  const _BattleBanner({required this.onOpen});

  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => _Card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle(
          icon: Icons.shield_rounded,
          title: '戦闘が始まっています',
          color: AppColors.danger,
        ),
        const SizedBox(height: 6),
        const Text(
          '遭遇・探索・戦闘のあいだは、バトルの画面で操作します。',
          style: TextStyle(fontSize: 13, color: AppColors.inkSoft),
        ),
        const SizedBox(height: 12),
        _GradientButton(
          label: 'バトルへ',
          icon: Icons.shield_rounded,
          onPressed: onOpen,
        ),
      ],
    ),
  );
}

/// 宣言のあとに Bot が知らせた結果。
class _LogCard extends StatelessWidget {
  const _LogCard({
    required this.messages,
    required this.mention,
    required this.onClear,
  });

  final List<DiscordMessage> messages;
  final RegExp mention;
  final VoidCallback onClear;

  String _plain(String content) => [
    for (final part in splitDiscordCodeBlocks(content.replaceAll(mention, '')))
      part.text,
  ].join('\n').trim();

  @override
  Widget build(BuildContext context) => _Card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(
          icon: Icons.local_florist_rounded,
          title: 'できごと',
          trailing: IconButton(
            tooltip: '消す',
            onPressed: onClear,
            icon: const Icon(
              Icons.close_rounded,
              size: 18,
              color: AppColors.inkSoft,
            ),
            visualDensity: VisualDensity.compact,
          ),
        ),
        for (final m in messages)
          if (_plain(m.content).isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                color: AppColors.blush.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                _plain(m.content),
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.ink,
                  height: 1.5,
                ),
              ),
            ),
      ],
    ),
  );
}

/// エリアの説明の文章。
class _FlavorCard extends StatelessWidget {
  const _FlavorCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => _Card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle(icon: Icons.menu_book_rounded, title: 'このエリアについて'),
        const SizedBox(height: 10),
        Text(
          text,
          style: const TextStyle(
            fontSize: 13.5,
            color: AppColors.ink,
            height: 1.75,
          ),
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
IconData facilityActionIcon(String action) {
  if (action.contains('宿泊')) return Icons.bed_rounded;
  if (action.contains('購入')) return Icons.shopping_bag_rounded;
  if (action.contains('売却')) return Icons.sell_rounded;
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
  if (action.contains('移動') || action.contains('行き先')) {
    return Icons.map_rounded;
  }
  return Icons.star_rounded;
}

/// 施設と、そこでできること。
class _FacilityList extends StatelessWidget {
  const _FacilityList({required this.facilities, required this.town});

  final List<AdventureFacility> facilities;
  final bool town;

  @override
  Widget build(BuildContext context) => _Card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(
          icon: town ? Icons.storefront_rounded : Icons.signpost_rounded,
          title: town ? '町の施設' : 'エリアの見どころ',
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 8.0;
            final columns = constraints.maxWidth >= 280 ? 2 : 1;
            final width =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final f in facilities)
                  SizedBox(
                    width: width,
                    child: _FacilityTile(facility: f),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}

class _FacilityTile extends StatelessWidget {
  const _FacilityTile({required this.facility});

  final AdventureFacility facility;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.blush),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: const BoxDecoration(
                gradient: AppColors.gradient,
                shape: BoxShape.circle,
              ),
              child: Icon(
                facilityIcon(facility.name),
                size: 15,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                facility.name,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.ink,
                ),
              ),
            ),
          ],
        ),
        if (facility.actions.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final a in facility.actions)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.blush.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        facilityActionIcon(a),
                        size: 12,
                        color: AppColors.raspberry,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        a,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ],
    ),
  );
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => _Card(
    child: Row(
      children: [
        const Icon(Icons.cloud_off_rounded, color: AppColors.inkSoft),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(fontSize: 13, color: AppColors.ink),
          ),
        ),
        TextButton(onPressed: onRetry, child: const Text('再読み込み')),
      ],
    ),
  );
}
