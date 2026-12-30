import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'garden_ornament.dart';

/// 見出しの下に部品（画面の切り替えなど）を足す。無ければ見出しだけ。
Widget withSubHeader(Widget header, Widget? sub) => sub == null
    ? header
    : Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [header, const SizedBox(height: 8), sub],
      );

/// 見出しの木苺の挿絵を押したときに、ホームへ戻る先（AppShell が置く）。
class HomeLink extends InheritedWidget {
  const HomeLink({super.key, required this.onHome, required super.child});

  final VoidCallback onHome;

  static VoidCallback? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HomeLink>()?.onHome;

  @override
  bool updateShouldNotify(HomeLink oldWidget) => onHome != oldWidget.onHome;
}

/// 各ページで同じ位置に題名とメニューを置く。長い部屋名は飾りより優先する。
/// 木苺の挿絵を押すとホームへ戻る（[HomeLink] があるとき。狭いときや長い題名では、挿絵を小さくして残す）。
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.icon,
    this.onMenu,
    this.onBack,
    this.backLabel = '戻る',
  });

  final String title;
  final IconData? icon;
  final VoidCallback? onMenu;

  /// 開いた元の画面へ戻る。あれば、左のアイコンの場所を戻るボタンにする。
  final VoidCallback? onBack;

  /// 戻るボタンの説明（「ステータスへ戻る」など）。
  final String backLabel;

  @override
  Widget build(BuildContext context) {
    final compact =
        MediaQuery.sizeOf(context).width < 355 ||
        MediaQuery.textScalerOf(context).scale(17) > 20;
    final onHome = HomeLink.maybeOf(context);
    final roomy = !compact && title.length <= 10;
    final mark = DecoratedBox(
      decoration: BoxDecoration(color: AppColors.petal, shape: BoxShape.circle),
      child: Padding(
        padding: const EdgeInsets.all(9),
        child: Icon(
          onBack != null
              ? Icons.arrow_back_ios_new_rounded
              : icon ?? Icons.local_florist_rounded,
          size: 18,
          color: AppColors.raspberry,
        ),
      ),
    );
    return Container(
      decoration: glassCard(radius: 25, opacity: .96),
      padding: const EdgeInsets.all(3),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.petal),
          borderRadius: BorderRadius.circular(21),
        ),
        child: Row(
          children: [
            // 戻るボタンは、押せる広さを見た目の丸より広く取る（並ぶ位置はアイコンと同じ）
            if (onBack case final back?)
              Tooltip(
                message: backLabel,
                child: Semantics(
                  button: true,
                  label: backLabel,
                  child: InkResponse(
                    radius: 24,
                    onTap: back,
                    child: SizedBox.square(
                      dimension: 48,
                      child: Center(child: mark),
                    ),
                  ),
                ),
              )
            else
              Padding(padding: const EdgeInsets.only(left: 6), child: mark),
            SizedBox(width: onBack == null ? 10 : 4),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .6,
                  ),
                ),
              ),
            ),
            if (onHome != null)
              Tooltip(
                message: 'ホーム',
                child: Semantics(
                  button: true,
                  label: 'ホーム',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: onHome,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      child: GardenSprig(width: roomy ? 59 : 38),
                    ),
                  ),
                ),
              )
            else if (roomy)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: GardenSprig(width: 59),
              ),
            if (onMenu != null) ...[
              SizedBox(
                height: 20,
                child: VerticalDivider(width: 1, color: AppColors.thread),
              ),
              IconButton(
                tooltip: 'メニュー',
                onPressed: onMenu,
                icon: Icon(Icons.menu_rounded, color: AppColors.raspberry),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
