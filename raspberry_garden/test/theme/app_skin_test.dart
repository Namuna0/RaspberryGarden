import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/navigation/side_menu.dart';
import 'package:raspberry_garden/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  // スキンはアプリ全体で1つなので、ほかのテストに持ち越さない
  tearDown(() => AppSkins.current.value = AppSkin.raspberry);

  test('スキンを変えると、色と背景の絵が変わり、次の起動のために覚えておく', () async {
    expect(AppColors.raspberry, SkinPalette.raspberry.accent);
    expect(AppColors.wallpaper, 'assets/images/main.webp');

    await AppSkins.select(AppSkin.noir);
    expect(AppColors.raspberry, SkinPalette.noir.accent);
    expect(AppColors.ink, SkinPalette.noir.ink);
    expect(AppColors.wallpaper, 'assets/images/skin_noir.webp');

    AppSkins.current.value = AppSkin.raspberry;
    await AppSkins.load();
    expect(AppSkins.current.value, AppSkin.noir);
  });

  test('保存が無い・読めないときは、もとの見た目', () async {
    SharedPreferences.setMockInitialValues({'app_skin': 'unknown'});
    AppSkins.current.value = AppSkin.noir;
    await AppSkins.load();
    expect(AppSkins.current.value, AppSkin.raspberry);
  });

  testWidgets('メニューの下の小さなアイコンで、苺色と黒を切り換える', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: SkinSwitcher())),
      ),
    );
    expect(find.byKey(const ValueKey('skin-raspberry')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('skin-noir')));
    await tester.pumpAndSettle();
    expect(AppSkins.current.value, AppSkin.noir);
    final dot = tester.widget<Semantics>(
      find
          .ancestor(
            of: find.byKey(const ValueKey('skin-noir')),
            matching: find.byType(Semantics),
          )
          .first,
    );
    expect(dot.properties.selected, isTrue);

    await tester.tap(find.byKey(const ValueKey('skin-raspberry')));
    await tester.pumpAndSettle();
    expect(AppSkins.current.value, AppSkin.raspberry);
  });

  testWidgets('スキンを変えると、開いている画面はそのままで色が変わる', (tester) async {
    await tester.pumpWidget(
      AppSkinScope(
        builder: (context) => MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: _Sample()),
        ),
      ),
    );
    Color shown() => tester.widget<Text>(find.text('見本')).style!.color!;
    expect(shown(), SkinPalette.raspberry.ink);
    final state = tester.state<_SampleState>(find.byType(_Sample));

    await AppSkins.select(AppSkin.noir);
    await tester.pump();
    expect(shown(), SkinPalette.noir.ink);
    // 画面の状態は作り直さない
    expect(tester.state<_SampleState>(find.byType(_Sample)), same(state));
  });

  test('PCでもスマホと同じボタンの大きさにする（PCだけ詰まった配置にならない）', () {
    for (final platform in [TargetPlatform.android, TargetPlatform.windows]) {
      debugDefaultTargetPlatformOverride = platform;
      try {
        final theme = AppTheme.light;
        expect(theme.visualDensity, VisualDensity.standard);
        expect(theme.materialTapTargetSize, MaterialTapTargetSize.padded);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    }
  });
}

/// const で置いても、描き直せば新しい色になる見本。
class _Sample extends StatefulWidget {
  const _Sample();

  @override
  State<_Sample> createState() => _SampleState();
}

class _SampleState extends State<_Sample> {
  @override
  Widget build(BuildContext context) =>
      Text('見本', style: TextStyle(color: AppColors.ink));
}
