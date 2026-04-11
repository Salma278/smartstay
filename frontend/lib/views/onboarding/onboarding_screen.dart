import 'package:flutter/material.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/widgets/buttons/primary_button.dart';


class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageCtrl = PageController();
  int _index = 0;

  final List<_OnbItem> _items = const [
    _OnbItem(
      useLogo: true,
      title1: "Bienvenue sur",
      title2: "SmartStay",
      title1Color: Color(0xFF052D9C),
      title2Color: Color(0xFFDC1616),
      subtitle:
          "Trouve ton logement étudiant rapidement et facilement en Tunisie.",
    ),
    _OnbItem(
      icon: Icons.verified_rounded,
      title1: "Logements",
      title2: "Fiables",
      title1Color: Color(0xFF052D9C),
      title2Color: Color(0xFFDC1616),
      subtitle: "Une expérience moderne, rapide et agréable.",
    ),
    _OnbItem(
      icon: Icons.chat_bubble_rounded,
      title1: "Contact",
      title2: "Facile",
      title1Color: Color(0xFF052D9C),
      title2Color: Color(0xFFDC1616),
      subtitle: "Discute et réserve ton logement en quelques clics.",
    ),
  ];

  bool get _isLast => _index == _items.length - 1;

  void _goLogin() {
    Navigator.pushReplacementNamed(context, '/login');
  }

  void _next() {
    if (_isLast) {
      _goLogin();
    } else {
      _pageCtrl.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: ColoredBox(
        color: AppColors.background,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    const Spacer(),
                    if (!_isLast)
                      TextButton(
                        onPressed: _goLogin,
                        child: const Text(
                          "Passer",
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.secondary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageCtrl,
                  itemCount: _items.length,
                  onPageChanged: (i) {
                    setState(() => _index = i);
                  },
                  itemBuilder: (_, i) => _OnbPage(item: _items[i]),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_items.length, (i) {
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: i == _index ? 20 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      color: i == _index
                          ? AppColors.secondary
                          : Colors.grey.shade300,
                    ),
                  );
                }),
              ),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSettings.defaultPadding,
                ),
                child: PrimaryButton(
                  text: _isLast ? "Commencer" : "Suivant",
                  onPressed: _next,
                ),
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnbPage extends StatelessWidget {
  const _OnbPage({required this.item});

  final _OnbItem item;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 30),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (item.useLogo)
            Image.asset(
              AppSettings.logoPath,
              height: 230,
              errorBuilder: (_, _, _) =>
                  const Icon(Icons.home_rounded, size: 100),
            )
          else
            Icon(item.icon, size: 100, color: const Color(0xFF2563EB)),
          const SizedBox(height: 34),
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w900,
                height: 1.15,
              ),
              children: [
                TextSpan(
                  text: "${item.title1}\n",
                  style: TextStyle(color: item.title1Color),
                ),
                TextSpan(
                  text: item.title2,
                  style: TextStyle(color: item.title2Color),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            item.subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              color: Color(0xFF64748B),
              height: 1.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _OnbItem {
  final bool useLogo;
  final IconData? icon;
  final String title1;
  final String title2;
  final Color title1Color;
  final Color title2Color;
  final String subtitle;

  const _OnbItem({
    this.useLogo = false,
    this.icon,
    required this.title1,
    required this.title2,
    required this.title1Color,
    required this.title2Color,
    required this.subtitle,
  });
}
