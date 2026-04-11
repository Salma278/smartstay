import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/views/onboarding/onboarding_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  Timer? _timer;

  late final AnimationController _logoCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  late final AnimationController _floatCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat(reverse: true);

  late final AnimationController _glowCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);

  @override
  void initState() {
    super.initState();

    Future.delayed(const Duration(milliseconds: 120), () {
      if (!mounted) return;
      _logoCtrl.forward();
    });

    _timer = Timer(Duration(seconds: AppSettings.splashDuration), () {
      if (!mounted) return;
      Navigator.of(
        context,
      ).pushReplacement(_fadeRoute(const OnboardingScreen()));
    });
  }

  Route _fadeRoute(Widget page) {
    return PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 650),
      pageBuilder: (_, animation, _) => page,
      transitionsBuilder: (_, animation, _, child) {
        final fade = CurvedAnimation(
          parent: animation,
          curve: Curves.easeInOut,
        );
        return FadeTransition(opacity: fade, child: child);
      },
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _logoCtrl.dispose();
    _floatCtrl.dispose();
    _glowCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);

    final pop = CurvedAnimation(parent: _logoCtrl, curve: Curves.elasticOut);

    final fadeIn = CurvedAnimation(
      parent: _logoCtrl,
      curve: Curves.easeOutCubic,
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SizedBox.expand(
        child: ColoredBox(
          color: AppColors.background,
          child: SafeArea(
            child: Center(
              child: AnimatedBuilder(
                animation: Listenable.merge([_logoCtrl, _floatCtrl, _glowCtrl]),
                builder: (_, _) {
                  final floatY = (1 - _floatCtrl.value) * 10;
                  final tiltX = 0.10 * math.sin(_floatCtrl.value * math.pi * 2);
                  final tiltY = 0.10 * math.cos(_floatCtrl.value * math.pi * 2);

                  return Opacity(
                    opacity: fadeIn.value,
                    child: Transform.translate(
                      offset: Offset(0, -floatY),
                      child: Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.0016)
                          ..rotateX(tiltX)
                          ..rotateY(tiltY)
                          ..scale(0.90 + (0.10 * pop.value)),
                        child: Semantics(
                          label: AppSettings.logoSemanticLabel,
                          image: true,
                          child: SizedBox(
                            width: size.width * 0.58,
                            child: Image.asset(
                              AppSettings.logoPath,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
