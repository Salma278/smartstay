import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_color.dart';
import '../../core/theme/app_decoration.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageCtrl = PageController(); //controller les pages view
  int _index = 0; //conteur de pages

  final List<_OnbItem> _items = const [
    //met les pages de onbording dans une list
    _OnbItem(
      useLogo: true,
      title1: "Bienvenue sur",
      title2: "SmartStay",
      title1Color: AppColors.authGradientStart,
      title2Color: AppColors.hexFFDC1616,
      subtitle:
          "Trouve ton logement étudiant rapidement et facilement en Tunisie.",
    ),
    _OnbItem(
      icon: Icons.verified_rounded, //icon pour logement fiable
      title1: "Logements",
      title2: "Fiables",
      title1Color: AppColors.authGradientStart,
      title2Color: AppColors.hexFFDC1616,
      subtitle: "Une expérience moderne, rapide et agréable.",
    ),
    _OnbItem(
      icon: Icons.chat_bubble_rounded,
      title1: "Contact",
      title2: "Facile",
      title1Color: AppColors.authGradientStart,
      title2Color: AppColors.hexFFDC1616,
      subtitle: "Discute et réserve ton logement en quelques clics.",
    ),
  ];

  bool get _isLast => _index == _items.length - 1; //check de index

  Future<void> _goLogin() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('has_seen_onboarding', true);
    if (!mounted) return;
    Navigator.pushReplacementNamed(
      context,
      '/login',
    ); //ouvrir le page login sans return au back
  }

  Future<void> _next() async {
    //responsable sur commencer ou suivant selon index
    if (_isLast) {
      await _goLogin();
    } else {
      _pageCtrl.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  void dispose() {
    //pour eviter le memory lack et probleme de perfermance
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
                padding: const AppSpacingInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    const Spacer(), //widget dans flutter utilise des espace flexible (vide)
                    if (!_isLast)
                      TextButton(
                        onPressed: () {
                          _goLogin();
                        },
                        child: const Text(
                          "Passer",
                          style: AppTextStyles.style(
                            fontWeight: FontWeight.w700,
                            color: AppColors.seed,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              //PageView pour afficher les pages d'onboarding
              Expanded(
                //permet le widget de prend espace vide reste
                child: PageView.builder(
                  controller: _pageCtrl,
                  itemCount: _items.length,
                  //mise à jour de l'index lorsque la page change
                  onPageChanged: (i) {
                    setState(() => _index = i);
                  },
                  itemBuilder: (_, i) =>
                      _OnbPage(item: _items[i]), //construction de chaque page
                ),
              ),
              Row(
                //indicateurs de page
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_items.length, (i) {
                  //creation automatiquement de list d'element et utilise une boucle automatique
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const AppSpacingInsets.symmetric(horizontal: 4),
                    width: i == _index ? 20 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      borderRadius: AppRadius.circular(20),
                      color: i == _index
                          ? AppColors.seed
                          : AppColors.grey.shade300,
                    ),
                  );
                }),
              ),
              const SizedBox(height: 20),
              Padding(
                //bouton principale
                padding: const AppSpacingInsets.symmetric(horizontal: 20),
                child: _OnboardingPrimaryButton(
                  text: _isLast ? "Commencer" : "Suivant",
                  icon: Icons.arrow_forward_rounded,
                  onPressed: () {
                    _next();
                  },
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

//Widget qui représente une page d'onboarding
class _OnbPage extends StatelessWidget {
  const _OnbPage({required this.item});
  final _OnbItem item;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const AppSpacingInsets.symmetric(horizontal: 30),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          //afficher logo ou icône
          if (item.useLogo)
            Image.asset(
              "assets/logo.jpeg",
              height: 230,
              errorBuilder:
                  (_, _, _) => //si l'image n'existe pas
                      const Icon(Icons.home_rounded, size: 100),
            )
          else
            Icon(item.icon, size: 100, color: AppColors.seed),
          const SizedBox(height: 10),
          RichText(
            //titre avec deux couleurs
            textAlign: TextAlign.center,
            text: TextSpan(
              style: const AppTextStyles.style(
                fontSize: 26,
                fontWeight: FontWeight.bold,
              ),
              children: [
                TextSpan(
                  text: "${item.title1} ",
                  style: AppTextStyles.style(color: item.title1Color),
                ),
                TextSpan(
                  text: item.title2,
                  style: AppTextStyles.style(color: item.title2Color),
                ),
              ],
            ),
          ),
          const SizedBox(height: 15),
          Text(
            //sous-titre
            item.subtitle,
            textAlign: TextAlign.center,
            style: const AppTextStyles.style(
              fontSize: 15,
              color: AppColors.black54,
            ),
          ),
        ],
      ),
    );
  }
}

//Modèle de données pour une page Onboarding
class _OnbItem {
  final IconData? icon;
  final bool useLogo;
  final String title1;
  final String title2;
  final Color title1Color;
  final Color title2Color;
  final String subtitle;

  const _OnbItem({
    this.icon,
    this.useLogo = false,
    required this.title1,
    required this.title2,
    required this.title1Color,
    required this.title2Color,
    required this.subtitle,
  });
}

class _OnboardingPrimaryButton extends StatelessWidget {
  const _OnboardingPrimaryButton({
    required this.text,
    required this.icon,
    required this.onPressed,
  });

  final String text;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: AppRadius.circular(40),
          gradient: AppDecoration.authButtonGradient,
          boxShadow: AppDecoration.authButtonShadow,
        ),
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.transparent,
            shadowColor: AppColors.transparent,
            shape: RoundedRectangleBorder(borderRadius: AppRadius.circular(40)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                text,
                style: const AppTextStyles.style(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: AppColors.white,
                  fontFamily: 'Inter',
                ),
              ),
              const SizedBox(width: 10),
              Icon(icon, color: AppColors.white, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
