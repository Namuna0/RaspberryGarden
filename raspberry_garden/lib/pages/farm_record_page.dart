import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/farm_record.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/adventure/area_parts.dart';
import '../widgets/character/character_login_form.dart';
import '../widgets/character/farm_record_sheet.dart';
import '../widgets/garden_page.dart';
import '../widgets/info_card.dart';
import '../widgets/page_header.dart';

/// キャラクター記録の「農地記録」。農地ごとに、納屋・設置アイテム・敷地・栽培スペース・養牧スペースを見せる。
/// 鉛筆を押すと、その農地の記録を書き直せる。
class FarmRecordPage extends StatefulWidget {
  const FarmRecordPage({
    super.key,
    required this.session,
    required this.title,
    required this.icon,
    this.active = true,
    this.onOpenMenu,
    this.subHeader,
  });

  final AppSession session;
  final String title;
  final IconData icon;

  /// 表示されているか。表示に切り替わったときに読み直す。
  final bool active;
  final VoidCallback? onOpenMenu;
  final Widget? subHeader;

  @override
  State<FarmRecordPage> createState() => _FarmRecordPageState();
}

class _FarmRecordPageState extends State<FarmRecordPage> {
  FarmRecords? _records;
  String? _error;
  bool _needsLogin = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(covariant FarmRecordPage oldWidget) {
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
      final records = await widget.session.character.farmRecords(
        me: widget.session.userId,
      );
      if (!mounted) return;
      setState(() {
        _records = records;
        _needsLogin = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _needsLogin = e.statusCode == 409;
        _error = e.message;
      });
    } catch (e) {
      debugPrint('farm record load error: $e');
      if (mounted) setState(() => _error = '通信できませんでした');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit(FarmRecord record) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FarmRecordSheet(session: widget.session, record: record),
    );
    if (saved == true && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => GardenPage(
    header: withSubHeader(
      PageHeader(
        title: widget.title,
        icon: widget.icon,
        onMenu: widget.onOpenMenu,
      ),
      widget.subHeader,
    ),
    body: _body(),
  );

  Widget _body() {
    if (_needsLogin) {
      return CharacterLoginCard(
        session: widget.session,
        onLoggedIn: (_) => _load(),
      );
    }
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
    final records = _records;
    if (records == null) {
      return Center(
        child: CircularProgressIndicator(color: AppColors.raspberry),
      );
    }
    return RefreshIndicator(
      color: AppColors.raspberry,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 20),
        children: [
          if (records.message.isNotEmpty) ...[
            InfoCard(text: records.message),
            const SizedBox(height: 12),
          ],
          AreaCard(
            child: Row(
              children: [
                Icon(
                  Icons.person_rounded,
                  size: 18,
                  color: AppColors.raspberry,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    records.name,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (final farm in records.farms) ...[
            const SizedBox(height: 12),
            _FarmCard(record: farm, onEdit: () => _edit(farm)),
          ],
        ],
      ),
    );
  }
}

/// 農地1か所の記録。まだ何も書いていない農地は、見出しと案内だけにする。
class _FarmCard extends StatelessWidget {
  const _FarmCard({required this.record, required this.onEdit});

  final FarmRecord record;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) => AreaCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          icon: Icons.grass_rounded,
          title: record.name,
          trailing: IconButton(
            tooltip: '${record.name}の記録を書く',
            visualDensity: VisualDensity.compact,
            onPressed: onEdit,
            icon: Icon(
              Icons.edit_rounded,
              size: 18,
              color: AppColors.raspberry,
            ),
          ),
        ),
        if (record.isEmpty)
          Text(
            'まだ記録がありません',
            style: TextStyle(color: AppColors.inkSoft, fontSize: 12.5),
          )
        else ...[
          _row('納屋', record.barn),
          _row('設置アイテム', record.placed),
          _row('敷地', record.lot, gauge: true),
          _row('栽培スペース', record.crop, gauge: true, contents: record.crops),
          _row(
            '養牧スペース',
            record.pasture,
            gauge: true,
            contents: record.livestock,
          ),
        ],
      ],
    ),
  );

  Widget _row(
    String label,
    String value, {
    bool gauge = false,
    String contents = '',
  }) {
    final ratio = gauge ? _ratio(value) : null;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 96,
                child: Text(
                  label,
                  style: TextStyle(
                    color: AppColors.raspberry,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  value.isEmpty ? '—' : value,
                  style: TextStyle(
                    color: value.isEmpty ? AppColors.inkSoft : AppColors.ink,
                    fontSize: 13.5,
                    fontWeight: gauge ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
            ],
          ),
          if (ratio != null) ...[
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 5,
                color: AppColors.raspberry,
                backgroundColor: AppColors.blush,
              ),
            ),
          ],
          if (contents.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final item in contents.split('\n'))
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.blush),
                    ),
                    child: Text(
                      item,
                      style: TextStyle(color: AppColors.ink, fontSize: 12.5),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// 「2/6」の割合。書かれていない・全体が0のときは null（棒を出さない）。
  static double? _ratio(String space) {
    final parts = space.split('/').map(int.tryParse).toList();
    if (parts case [final used?, final total?] when total > 0) {
      return (used / total).clamp(0, 1).toDouble();
    }
    return null;
  }
}
