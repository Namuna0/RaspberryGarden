import 'dart:ui' as ui;

import 'package:flutter/material.dart';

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
        boxShadow: const [
          BoxShadow(color: Color(0x33794860), blurRadius: 18, blurStyle: BlurStyle.outer),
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
                docked ? const Color(0xE6FBD9E7) : const Color(0xDEFFECF5),
                const Color(0xD9FFF4F9),
                const Color(0xD4FFFAFC),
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
