import 'package:flutter/material.dart';
import 'package:smartstay/model/auth%202/data/repositories/api_auth_repository.dart';
import 'package:smartstay/views/home/api_property_repository.dart';
import 'package:smartstay/views/home/add_listing_page.dart';
import 'package:smartstay/views/home/home_page.dart';
import 'package:smartstay/views/home/property.dart';
import 'package:smartstay/views/home/saved_page.dart';

import '../../core/constants/app_color.dart';
import '../chat/message_page.dart';
import '../profile/profile_page.dart';
import '../reservations/reservations_page.dart';

class NavigatorScreen extends StatefulWidget {
  const NavigatorScreen({super.key});

  static _NavigatorScreenState? of(BuildContext context) {
    return context.findAncestorStateOfType<_NavigatorScreenState>();
  }

  @override
  State<NavigatorScreen> createState() => _NavigatorScreenState();
}

class _NavigatorScreenState extends State<NavigatorScreen> {
  final ApiAuthRepository _authRepository = ApiAuthRepository();
  final ApiPropertyRepository _propertyRepository = ApiPropertyRepository();

  bool _isOwner = false;
  int _selectedIndex = 0;
  bool _isLoading = true;
  String? _errorMessage;
  List<Property> produits = const [];

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final session = await _authRepository.getSavedSession();
    if (!mounted) return;

    if (session == null) {
      Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
      return;
    }

    _isOwner = session.isOwner;

    await _loadProperties();
  }

  Future<void> _loadProperties() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final data = await _propertyRepository.fetchProperties();
      if (!mounted) return;
      setState(() {
        produits = data;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _toggleFavorite(Property property) async {
    final index = produits.indexWhere(
      (item) => item.logementId == property.logementId,
    );
    if (index == -1) {
      return;
    }

    final previous = produits[index];
    final optimistic = previous.copyWith(favorite: !previous.favorite);
    setState(() {
      produits[index] = optimistic;
    });

    try {
      final updated = await _propertyRepository.toggleFavorite(previous);
      if (!mounted) return;
      setState(() {
        produits[index] = updated;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        produits[index] = previous;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.toString().replaceFirst('Exception: ', ''),
          ),
        ),
      );
    }
  }

  Future<void> _onTap(int index) async {
    if (_selectedIndex == index) {
      if (index == 0) {
        await _loadProperties();
      }
      return;
    }

    setState(() => _selectedIndex = index);

    if (index == 0) {
      await _loadProperties();
    }
  }

  void goToHome() {
    if (_selectedIndex == 0) return;
    setState(() => _selectedIndex = 0);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(
        produits: produits,
        onFavoriteTap: _toggleFavorite,
        onRefresh: _loadProperties,
      ),
      SavedPage(produits: produits, onFavoriteTap: _toggleFavorite),
      const MessagePage(),
      const ProfilePage(),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      extendBody: true,
      body: _buildBody(pages),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        child: Container(
          height: 78,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.06),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: _NavButton(
                  icon: Icons.home_rounded,
                  label: 'Home',
                  selected: _selectedIndex == 0,
                  onTap: () async => _onTap(0),
                ),
              ),
              Expanded(
                child: _NavButton(
                  icon: Icons.favorite_rounded,
                  label: 'Saved',
                  selected: _selectedIndex == 1,
                  onTap: () async => _onTap(1),
                ),
              ),
              const SizedBox(width: 8),
              _CenterActionButton(
                icon: Icons.event_note_rounded,
                onTap: () async {
                  if (_isOwner) {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const AddListingPage(),
                      ),
                    );
                  } else {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const ReservationsPage(),
                      ),
                    );
                  }
                  await _loadProperties();
                },
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _NavButton(
                  icon: Icons.chat_bubble_rounded,
                  label: 'Chat',
                  selected: _selectedIndex == 2,
                  onTap: () async => _onTap(2),
                ),
              ),
              Expanded(
                child: _NavButton(
                  icon: Icons.person_rounded,
                  label: 'Profile',
                  selected: _selectedIndex == 3,
                  onTap: () async => _onTap(3),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(List<Widget> pages) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.wifi_off_rounded,
                size: 44,
                color: AppColors.primary,
              ),
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textDark,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: _loadProperties,
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      );
    }

    return IndexedStack(index: _selectedIndex, children: pages);
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              duration: const Duration(milliseconds: 180),
              scale: selected ? 1.08 : 1,
              child: Icon(
                icon,
                size: 22,
                color: selected ? AppColors.primary : AppColors.hint,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? AppColors.primary : AppColors.hint,
              ),
            ),
            const SizedBox(height: 2),
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              height: 3,
              width: selected ? 16 : 0,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CenterActionButton extends StatefulWidget {
  const _CenterActionButton({
    required this.icon,
    required this.onTap,
  });

  final IconData icon;
  final Future<void> Function() onTap;

  @override
  State<_CenterActionButton> createState() => _CenterActionButtonState();
}

class _CenterActionButtonState extends State<_CenterActionButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) async {
        setState(() => _pressed = false);
        await widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.92 : 1,
        duration: const Duration(milliseconds: 120),
        child: Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.primary,
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withOpacity(0.28),
                blurRadius: 16,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: Icon(widget.icon, color: Colors.white, size: 28),
        ),
      ),
    );
  }
}
