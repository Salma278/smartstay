import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:smartstay/core/auth/auth_provider.dart';

import '../../core/constants/app_color.dart';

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

    _timer = Timer(const Duration(seconds: 2), _bootstrap);
  }

  Future<void> _bootstrap() async {
    if (!mounted) return;

    final authProvider = context.read<AuthProvider>();
    try {
      // Avoid being stuck on splash if session restore hangs on a slow network.
      await authProvider
          .loadSession()
          .timeout(const Duration(seconds: 8));
    } on TimeoutException {
      debugPrint(
        'loadSession timeout on splash; continuing with current cached state.',
      );
    } catch (error) {
      debugPrint('loadSession failed on splash: $error');
    }
    final session = authProvider.currentUser;

    if (!mounted) return;

    if (session == null) {
      Navigator.pushReplacementNamed(context, '/onboarding');
      return;
    }

    if (session.isAdmin) {
      if (kIsWeb) {
        Navigator.pushReplacementNamed(context, '/admin/dashboard');
        return;
      }

      await authProvider.clearSession();
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, '/login');
      return;
    }

    Navigator.pushReplacementNamed(context, '/NavigatorScreen');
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
                builder: (_, child) {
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
                          ..scaleByDouble(
                            0.90 + (0.10 * pop.value),
                            0.90 + (0.10 * pop.value),
                            1.0,
                            1.0,
                          ),
                        child: Semantics(
                          label: 'Logo SmartStay',
                          image: true,
                          child: SizedBox(
                            width: size.width * 0.58,
                            child: Image.asset(
                              'assets/logo.jpeg',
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
