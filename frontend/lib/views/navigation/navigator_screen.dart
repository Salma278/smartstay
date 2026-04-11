import 'package:flutter/material.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/model/property.dart';
import 'package:smartstay/views/chat/message_page.dart';
import 'package:smartstay/views/home/add_listing_page.dart';
import 'package:smartstay/views/home/home_page.dart';
import 'package:smartstay/views/home/saved_page.dart';
import 'package:smartstay/views/profile/profile_page.dart';

class NavigatorScreen extends StatefulWidget {
  const NavigatorScreen({super.key});

  @override
  State<NavigatorScreen> createState() => _NavigatorScreenState();
}

class _NavigatorScreenState extends State<NavigatorScreen> {
  int _currentIndex = 0;

  List<Property> properties = [];

  void toggleFavorite(Property property) {
    setState(() {
      property.favorite = !property.favorite;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      const HomePage(),
      SavedPage(produits: properties, onFavoriteTap: toggleFavorite),
      const SizedBox(),
      const MessagePage(),
      const ProfilePage(),
    ];

    return Scaffold(
      body: pages[_currentIndex],

      // 🔥 Bottom Navigation (rounded + aligned)
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Container(
          height: 70,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(35),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _navItem(Icons.home, "Home", 0),
              _navItem(Icons.favorite, "Saved", 1),

              // 🔥 زر + في نفس ligne
              _plusButton(),

              _navItem(Icons.chat_bubble, "Chat", 3),
              _navItem(Icons.person, "Profile", 4),
            ],
          ),
        ),
      ),
    );
  }

  // 🔥 زر +
  Widget _plusButton() {
    return Container(
      height: 55,
      width: 55,
      decoration: BoxDecoration(
        color: AppColors.primary,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.15),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: IconButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AddListingPage()),
          );
        },
        icon: const Icon(Icons.add, color: Colors.white, size: 28),
      ),
    );
  }

  // 🔥 nav item
  Widget _navItem(IconData icon, String label, int index) {
    final isSelected = _currentIndex == index;

    return GestureDetector(
      onTap: () {
        setState(() {
          _currentIndex = index;
        });
      },
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppColors.primary.withOpacity(0.1)
                  : Colors.transparent,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 24,
              color: isSelected ? AppColors.primary : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isSelected ? AppColors.primary : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
