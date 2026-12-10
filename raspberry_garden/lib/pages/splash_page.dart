import 'package:flutter/material.dart';
import '../routes/white_fade.dart';
import '../theme/app_theme.dart';
import 'app_shell.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with TickerProviderStateMixin {
  late final AnimationController _fade;
  late final AnimationController _blink;
  bool _tapped = false;

  @override
  void initState() {
    super.initState();
    _fade = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _blink = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _fade.dispose();
    _blink.dispose();
    super.dispose();
  }

  Future<void> _goNext() async {
    if (_tapped) return;
    _tapped = true;

    await whiteFadeReplace(
      context: context,
      controller: _fade,
      nextPage: const AppShell(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _goNext,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset('assets/images/title.png', fit: BoxFit.cover),
            Positioned(
              left: 0,
              right: 0,
              bottom: MediaQuery.of(context).padding.bottom + 48,
              child: Center(
                child: FadeTransition(
                  opacity: Tween(begin: 0.35, end: 1.0).animate(
                    CurvedAnimation(parent: _blink, curve: Curves.easeInOut),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 9),
                    decoration: glassCard(radius: 22, opacity: 0.8),
                    child: const Text(
                      '♡ タップしてはじめる ♡',
                      style: TextStyle(
                        color: AppColors.raspberry,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            WhiteFadeOverlay(animation: _fade, curve: Curves.easeIn),
          ],
        ),
      ),
    );
  }
}
