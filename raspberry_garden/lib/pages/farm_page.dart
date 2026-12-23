import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/farm_status.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/garden_page.dart';
import '../widgets/info_card.dart';
import '../widgets/page_header.dart';

/// 農地の画面。農地エリアごとの今日の季節・天候と、借地契約・エリア効果を出す。
/// 季節と天候は Bot が毎日発表したものを読むだけで、アプリでは振らない。
class FarmPage extends StatefulWidget {
  const FarmPage({
    super.key,
    required this.session,
    this.active = true,
    this.onOpenMenu,
  });

  final AppSession session;

  /// 表示されているか。表示に切り替わったときに読み直す。
  final bool active;
  final VoidCallback? onOpenMenu;

  @override
  State<FarmPage> createState() => _FarmPageState();
}

class _FarmPageState extends State<FarmPage> {
  FarmStatus? _status;
  String? _error;
  bool _loading = false;

  /// 説明を開いている農地。
  final Set<String> _open = {};

  @override
  void initState() {
    super.initState();
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(covariant FarmPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _load();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final status = await widget.session.farm.status();
      if (mounted) setState(() => _status = status);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      debugPrint('farm load error: $e');
      if (mounted) setState(() => _error = '通信できませんでした');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => GardenPage(
    header: PageHeader(
      title: '農地',
      icon: Icons.grass_rounded,
      onMenu: widget.onOpenMenu,
    ),
    body: _body(),
  );

  Widget _body() {
    if (_error case final error?) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InfoCard(text: error),
            TextButton.icon(
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('読み直す'),
            ),
          ],
        ),
      );
    }
    final status = _status;
    if (status == null) {
      return Center(
        child: CircularProgressIndicator(color: AppColors.raspberry),
      );
    }
    return RefreshIndicator(
      color: AppColors.raspberry,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 16),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          InfoCard(text: _notice(status)),
          for (final farm in status.farms) ...[
            const SizedBox(height: 12),
            _FarmCard(
              farm: farm,
              open: _open.contains(farm.name),
              onToggle: () => setState(() {
                if (!_open.remove(farm.name)) _open.add(farm.name);
              }),
            ),
          ],
        ],
      ),
    );
  }

  static String _notice(FarmStatus status) {
    final at = status.announcedAt;
    String two(int n) => n.toString().padLeft(2, '0');
    return [
      if (at == null)
        '季節ロールの発表は、まだありません'
      else ...[
        '${at.month}/${at.day} ${two(at.hour)}:${two(at.minute)} の季節ロール',
        if (!status.current) '今日の発表はまだです。前回の結果を出しています',
      ],
      if (!status.hasAreaData) '農地の説明は、まだ登録されていません',
    ].join('\n');
  }
}

IconData _seasonIcon(String season) => switch (season) {
  '春' => Icons.local_florist_rounded,
  '夏' => Icons.wb_sunny_rounded,
  '秋' => Icons.eco_rounded,
  _ => Icons.ac_unit_rounded,
};

/// 農地1か所。今日の季節と天候をいつも出し、説明は開いて見る。
class _FarmCard extends StatelessWidget {
  const _FarmCard({
    required this.farm,
    required this.open,
    required this.onToggle,
  });

  final FarmArea farm;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final season = farm.season;
    return Container(
      decoration: descriptionCard(radius: 18),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: farm.hasDetails ? onToggle : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            farm.region,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.inkSoft,
                            ),
                          ),
                          Text(
                            farm.name,
                            style: TextStyle(
                              color: AppColors.raspberry,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (season != null) _SeasonChip(season: season),
                    if (farm.hasDetails)
                      Icon(
                        open
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        color: AppColors.inkSoft,
                        semanticLabel: open ? '説明を閉じる' : '説明を開く',
                      ),
                  ],
                ),
                if (season != null) ...[
                  const SizedBox(height: 8),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: farm.weather.isEmpty
                              ? 'なにもなし'
                              : '《${farm.weather}》',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: farm.weather.isEmpty
                                ? AppColors.inkSoft
                                : AppColors.ink,
                          ),
                        ),
                        if (farm.roll case final roll?)
                          TextSpan(
                            text: '　出目 $roll',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.inkSoft,
                            ),
                          ),
                        if (farm.effect.isNotEmpty)
                          TextSpan(text: '\n${farm.effect}'),
                      ],
                    ),
                    style: TextStyle(color: AppColors.ink, height: 1.6),
                  ),
                ],
                if (open) ..._details(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _details() => [
    const Divider(height: 22),
    if (farm.categories.isNotEmpty)
      Text(
        '〈${farm.categories.join(', ')}〉',
        style: TextStyle(fontSize: 13, color: AppColors.inkSoft),
      ),
    if (farm.leases.isNotEmpty)
      _section(
        '借地契約',
        farm.leases
            .map(
              (l) =>
                  '・《${l.name}》${l.condition.isEmpty ? '' : '：${l.condition}'}',
            )
            .join('\n'),
      ),
    if (farm.areaEffect.isNotEmpty) _section('エリア効果', farm.areaEffect),
    if (farm.flavor.isNotEmpty)
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Text(
          farm.flavor,
          style: TextStyle(fontSize: 13, height: 1.7, color: AppColors.inkSoft),
        ),
      ),
  ];

  Widget _section(String title, String text) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: AppColors.raspberry,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        Text(text, style: TextStyle(color: AppColors.ink, height: 1.6)),
      ],
    ),
  );
}

/// 今日の季節の札。
class _SeasonChip extends StatelessWidget {
  const _SeasonChip({required this.season});

  final String season;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(left: 8, right: 4),
    padding: const EdgeInsets.fromLTRB(10, 5, 12, 5),
    decoration: BoxDecoration(
      gradient: AppColors.gradient,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(_seasonIcon(season), size: 16, color: AppColors.onAccent),
        const SizedBox(width: 5),
        Text(
          season,
          style: const TextStyle(
            color: AppColors.onAccent,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    ),
  );
}
