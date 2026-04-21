import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:smartstay/core/utils/auth_flow.dart';
import 'package:smartstay/model/auth%202/data/repositories/api_auth_repository.dart';
import 'package:smartstay/views/home/api_property_repository.dart';
import 'package:smartstay/views/home/add_listing_page.dart';
import 'package:smartstay/views/home/home_page.dart';
import 'package:smartstay/views/home/property_filter.dart';
import 'package:smartstay/views/home/property.dart';
import 'package:smartstay/views/home/saved_page.dart';
import 'package:smartstay/views/assistant/assistant_memory_store.dart';
import 'package:smartstay/views/assistant/assistant_page.dart';
import 'package:smartstay/views/chat/api_chat_repository.dart';
import 'package:smartstay/views/chat/firebase_push_service.dart';

import '../../core/constants/app_color.dart';
import '../chat/message_page.dart';
import '../profile/profile_page.dart';
import '../reservations/reservations_page.dart';

class NavigatorScreen extends StatefulWidget {
  const NavigatorScreen({super.key});

  static NavigatorScreenState? of(BuildContext context) {
    return context.findAncestorStateOfType<NavigatorScreenState>();
  }

  @override
  State<NavigatorScreen> createState() => NavigatorScreenState();
}

class NavigatorScreenState extends State<NavigatorScreen> {
  final ApiAuthRepository _authRepository = ApiAuthRepository();
  final ApiPropertyRepository _propertyRepository = ApiPropertyRepository();
  final ApiChatRepository _chatRepository = ApiChatRepository();
  final FirebasePushService _pushService = FirebasePushService();
  final AssistantMemoryStore _assistantMemoryStore = AssistantMemoryStore();

  bool _isOwner = false;
  int _selectedIndex = 0;
  bool _isLoading = true;
  String? _errorMessage;
  PropertyFilter _activeFilter = const PropertyFilter();
  List<Property> produits = const [];
  int _chatUnreadCount = 0;
  Timer? _chatUnreadTimer;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
      _realtimeNotificationSub;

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
    await _loadUnreadChatCount();
    await _pushService.initialize();
    _attachRealtimeNotificationListener();
    _startRealtimeUnreadRefresh();
  }

  Future<void> _loadProperties([PropertyFilter? nextFilter]) async {
    final filter = nextFilter ?? _activeFilter;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _activeFilter = filter;
    });

    try {
      final data = await _propertyRepository.fetchProperties(filter: filter);
      if (!mounted) return;
      setState(() {
        produits = data;
      });
    } catch (error) {
      if (AuthFlow.isSessionExpiredError(error)) {
        await AuthFlow.logoutAndRedirectToLogin(
          context,
          authRepository: _authRepository,
          message: 'Session expirée, reconnecte-toi',
        );
        return;
      }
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
      if (AuthFlow.isSessionExpiredError(error)) {
        await AuthFlow.logoutAndRedirectToLogin(
          context,
          authRepository: _authRepository,
          message: 'Session expirée, reconnecte-toi',
        );
        return;
      }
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
    if (index == 2) {
      await _loadUnreadChatCount();
    }
  }

  Future<void> _loadUnreadChatCount() async {
    try {
      final conversations = await _chatRepository.fetchConversations();
      final total = conversations.fold<int>(0, (sum, item) => sum + item.unreadCount);
      if (!mounted) return;
      setState(() => _chatUnreadCount = total);
    } catch (_) {}
  }

  Future<void> _attachRealtimeNotificationListener() async {
    try {
      if (Firebase.apps.isEmpty) return;
      final session = await _authRepository.getSavedSession();
      final userId = session?.userId;
      if (userId == null || userId <= 0) return;

      await _realtimeNotificationSub?.cancel();
      _realtimeNotificationSub = FirebaseFirestore.instance
          .collection('notifications')
          .where('recipientId', isEqualTo: '$userId')
          .snapshots()
          .listen((_) {
        if (!mounted) return;
        _loadUnreadChatCount();
      });
    } catch (_) {}
  }

  void _startRealtimeUnreadRefresh() {
    _chatUnreadTimer?.cancel();
    _chatUnreadTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (!mounted) return;
      _loadUnreadChatCount();
    });
  }

  @override
  void dispose() {
    _pushService.unregisterCurrentToken();
    _realtimeNotificationSub?.cancel();
    _chatUnreadTimer?.cancel();
    super.dispose();
  }

  Future<void> _recordSearch(String query) async {
    await _assistantMemoryStore.recordSearch(query);
  }

  Future<void> _recordViewedProperty(Property property) async {
    await _assistantMemoryStore.recordViewedProperty(property);
  }

  Future<void> _openAssistant() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AssistantPage(
          properties: produits,
          activeFilter: _activeFilter,
          memoryStore: _assistantMemoryStore,
          onPropertyOpened: _recordViewedProperty,
        ),
      ),
    );
  }

  void goToHome() {
    if (_selectedIndex == 0) return;
    setState(() => _selectedIndex = 0);
  }

  Future<void> _openCenterAction() async {
    if (!_isOwner) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const ReservationsPage(),
        ),
      );
      await _loadProperties();
      return;
    }

    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(width: 56, child: Divider(thickness: 4)),
                const SizedBox(height: 16),
                const Text(
                  'Actions propriétaire',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 18),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  tileColor: const Color(0xFFF7F9FC),
                  leading: const Icon(Icons.event_note_rounded),
                  title: const Text('Gérer les demandes'),
                  subtitle: const Text('Accepter, refuser ou suivre les réservations'),
                  onTap: () => Navigator.of(context).pop('reservations'),
                ),
                const SizedBox(height: 10),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  tileColor: const Color(0xFFF7F9FC),
                  leading: const Icon(Icons.add_home_work_rounded),
                  title: const Text('Ajouter un logement'),
                  subtitle: const Text('Publier une nouvelle annonce'),
                  onTap: () => Navigator.of(context).pop('listing'),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || action == null) {
      return;
    }

    if (action == 'reservations') {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const ReservationsPage(),
        ),
      );
    } else if (action == 'listing') {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const AddListingPage(),
        ),
      );
    }

    if (mounted) {
      await _loadProperties();
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(
        produits: produits,
        onFavoriteTap: _toggleFavorite,
        onRefresh: _loadProperties,
        initialFilter: _activeFilter,
        onApplyFilter: _loadProperties,
        onSearchCommitted: _recordSearch,
        onPropertyOpened: _recordViewedProperty,
      ),
      SavedPage(
        produits: produits,
        onFavoriteTap: _toggleFavorite,
        onPropertyOpened: _recordViewedProperty,
      ),
      MessagePage(onOpenAssistant: _openAssistant),
      const ProfilePage(),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      extendBody: true,
      body: _buildBody(pages),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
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
                onTap: _openCenterAction,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _NavButton(
                  icon: Icons.chat_bubble_rounded,
                  label: 'Chat',
                  selected: _selectedIndex == 2,
                  badgeCount: _chatUnreadCount,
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
    this.badgeCount = 0,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;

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
            Stack(
              clipBehavior: Clip.none,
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
                if (badgeCount > 0)
                  Positioned(
                    right: -10,
                    top: -8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        badgeCount > 99 ? '99+' : '$badgeCount',
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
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
