import 'package:flutter/material.dart';

import '../../core/constants/app_color.dart';
import '../../core/theme/app_decoration.dart';
import '../navigation/navigator_screen.dart';

class FavoritesPage extends StatefulWidget {
  const FavoritesPage({super.key});

  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  final List<String> options = [
    'Swimming',
    'Reading',
    'Music',
    'Travel',
    'Gaming',
    'Cooking',
    'Photography',
    'Sport',
    'Movies',
    'Shopping',
    'Autre',
  ];

  String? selectedOption;
  String savedFavorite = '';
  final TextEditingController autreController = TextEditingController();

  @override
  void dispose() {
    autreController.dispose();
    super.dispose();
  }

  void saveFavorite() {
    setState(() {
      if (selectedOption == 'Autre') {
        savedFavorite = autreController.text.trim();
      } else {
        savedFavorite = selectedOption ?? '';
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Favorite saved successfully')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            _buildTopBar(context),
            const SizedBox(height: 20),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                child: Column(
                  children: [
                    _sectionCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Choose your favorite',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textDark,
                            ),
                          ),
                          const SizedBox(height: 15),
                          ...options.map(
                            (option) => RadioListTile<String>(
                              title: Text(option),
                              value: option,
                              groupValue: selectedOption,
                              activeColor: AppColors.primary,
                              onChanged: (value) {
                                setState(() {
                                  selectedOption = value;
                                  if (selectedOption != 'Autre') {
                                    autreController.clear();
                                  }
                                });
                              },
                            ),
                          ),
                          if (selectedOption == 'Autre') ...[
                            const SizedBox(height: 10),
                            TextField(
                              controller: autreController,
                              decoration: InputDecoration(
                                hintText: 'Write your favorite',
                                filled: true,
                                fillColor: AppColors.card,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          SizedBox(
                            width: double.infinity,
                            height: 54,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(40),
                                gradient: AppDecoration.authButtonGradient,
                                boxShadow: AppDecoration.authButtonShadow,
                              ),
                              child: ElevatedButton(
                                onPressed: saveFavorite,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  shadowColor: Colors.transparent,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(40),
                                  ),
                                ),
                                child: const Text(
                                  'Save',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 18,
                                    fontFamily: 'Inter',
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (savedFavorite.isNotEmpty)
                      _sectionCard(
                        child: Text(
                          'Saved favorite: $savedFavorite',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          _iconBox(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                final navigatorScreen = NavigatorScreen.of(context);
                if (navigatorScreen != null) {
                  navigatorScreen.goToHome();
                  return;
                }
                Navigator.pushReplacementNamed(context, '/NavigatorScreen');
              },
              child: const Center(
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: AppColors.textDark,
                  size: 20,
                ),
              ),
            ),
          ),
          const Spacer(),
          const Text(
            'Favorites',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
          const Spacer(),
          _iconBox(
            child: const Icon(
              Icons.favorite_border_rounded,
              color: AppColors.textDark,
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconBox({required Widget child}) {
    return Container(
      height: 48,
      width: 48,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Center(child: child),
    );
  }

  Widget _sectionCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}
