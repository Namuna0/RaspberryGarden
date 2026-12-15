import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 窓の内側だけで背後の絵をぼかす。文字や操作部には透過をかけない。
class GardenPopup extends StatelessWidget {
  const GardenPopup({
    super.key,
    required this.child,
    this.docked = false,
    this.height,
    this.constraints,
    this.margin,
    this.padding,
  });

  final Widget child;
  final bool docked;
  final double? height;
  final BoxConstraints? constraints;
  final EdgeInsetsGeometry? margin;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    const corner = Radius.circular(24);
    final radius = docked
        ? const BorderRadius.vertical(top: corner)
        : const BorderRadius.all(corner);
    return Container(
      height: height,
      margin: margin,
      constraints: constraints,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: AppSkins.palette.popupGlow,
            blurRadius: 18,
            blurStyle: BlurStyle.outer,
          ),
        ],
      ),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: const Color(0xEFFFFFFF), width: 1.25),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                // スキンの淡い色（苺色なら桃色、黒なら灰色）を上に重ねる
                docked ? AppSkins.palette.popupTint[0] : AppSkins.palette.popupTint[1],
                AppSkins.palette.popupTint[2],
                AppSkins.palette.popupTint[3],
              ],
              stops: const [0, .36, 1],
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
