import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/model/notification/domain/entities/notification_models.dart';
import 'package:smartstay/views/payments/owner_payments_page.dart';

class NotificationsInboxPage extends StatefulWidget {
  const NotificationsInboxPage({super.key});

  @override
  State<NotificationsInboxPage> createState() => _NotificationsInboxPageState();
}

class _NotificationsInboxPageState extends State<NotificationsInboxPage> {
  final _listNotificationsUseCase =
      InjectionContainer.I.notification.listNotificationsUseCase;
  final _markAllNotificationsAsReadUseCase =
      InjectionContainer.I.notification.markAllAsReadUseCase;
  final _markNotificationAsReadUseCase =
      InjectionContainer.I.notification.markAsReadUseCase;
  final _getSavedSessionUseCase =
      InjectionContainer.I.auth.getSavedSessionUseCase;

  bool _isLoading = true;
  String? _errorMessage;
  List<NotificationItem> _items = const [];
  Timer? _refreshTimer;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
  _realtimeNotificationSub;

  @override
  void initState() {
    super.initState();
    _load();
    _attachRealtimeListener();
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      _load(withLoader: false);
    });
  }

  @override
  void dispose() {
    _realtimeNotificationSub?.cancel();
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _attachRealtimeListener() async {
    try {
      if (Firebase.apps.isEmpty) return;
      final session = await _getSavedSessionUseCase();
      final userId = session?.userId;
      if (userId == null || userId <= 0) return;

      await _realtimeNotificationSub?.cancel();
      _realtimeNotificationSub = FirebaseFirestore.instance
          .collection('notifications')
          .where('recipientId', isEqualTo: '$userId')
          .snapshots()
          .listen(
            (_) {
              if (!mounted) return;
              _load(withLoader: false);
            },
            onError: (Object error) {
              // Safe fallback: disable realtime and keep current API-loaded list.
              _realtimeNotificationSub?.cancel();
              _realtimeNotificationSub = null;
            },
          );
    } catch (_) {}
  }

  Future<void> _load({bool withLoader = true}) async {
    if (withLoader) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }
    try {
      final data = await _listNotificationsUseCase();
      if (!mounted) return;
      setState(() {
        _items = data;
        _errorMessage = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _errorMessage = error.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted && withLoader) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _markAll() async {
    try {
      await _markAllNotificationsAsReadUseCase();
      if (!mounted) return;
      setState(() {
        _items = _items
            .map(
              (e) => NotificationItem(
                id: e.id,
                title: e.title,
                message: e.message,
                type: e.type,
                isRead: true,
                createdAt: e.createdAt,
                dataRefId: e.dataRefId,
                dataRefType: e.dataRefType,
              ),
            )
            .toList();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Toutes les notifications sont lues')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  Future<void> _openNotification(NotificationItem item) async {
    if (!item.isRead) {
      try {
        await _markNotificationAsReadUseCase(item.id);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _items = _items
            .map(
              (e) => e.id == item.id
                  ? NotificationItem(
                      id: e.id,
                      title: e.title,
                      message: e.message,
                      type: e.type,
                      isRead: true,
                      createdAt: e.createdAt,
                      dataRefId: e.dataRefId,
                      dataRefType: e.dataRefType,
                    )
                  : e,
            )
            .toList();
      });
    }

    if (!mounted) return;
    if (item.dataRefType == 'payment' || item.type.startsWith('PAYMENT_')) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => OwnerPaymentsPage(initialPaymentId: item.dataRefId),
        ),
      );
      if (mounted) {
        _load(withLoader: false);
      }
      return;
    }

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(item.title),
        content: Text(item.message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Notifications'),
        backgroundColor: AppColors.background,
        elevation: 0,
        actions: [
          TextButton(
            onPressed: _items.isEmpty ? null : _markAll,
            child: const Text('Tout lire'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? Center(
              child: Padding(
                padding: const AppSpacingInsets.all(20),
                child: Text(_errorMessage!, textAlign: TextAlign.center),
              ),
            )
          : _items.isEmpty
          ? const Center(child: Text('Aucune notification'))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const AppSpacingInsets.all(16),
                itemCount: _items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final item = _items[index];
                  return InkWell(
                    onTap: () => _openNotification(item),
                    borderRadius: AppRadius.circular(16),
                    child: Container(
                      padding: const AppSpacingInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: AppRadius.circular(16),
                        border: Border.all(
                          color: item.isRead
                              ? AppColors.hexFFE7ECF5
                              : AppColors.primary.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            item.isRead
                                ? Icons.notifications_none_rounded
                                : Icons.notifications_active_rounded,
                            color: item.isRead
                                ? AppColors.textGrey
                                : AppColors.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  style: const AppTextStyles.style(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textDark,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  item.message,
                                  style: const AppTextStyles.style(
                                    color: AppColors.textGrey,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!item.isRead)
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}
