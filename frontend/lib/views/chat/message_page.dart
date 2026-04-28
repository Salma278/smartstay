import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/utils/error_formatter.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/utils/image_picker_service.dart';
import 'package:smartstay/core/utils/picked_image_data.dart';
import 'package:smartstay/model/colocation/domain/entities/colocation_models.dart';
import 'package:smartstay/model/chat/domain/entities/chat_models.dart';
import 'package:smartstay/views/colocation/roommate_chat_page.dart';
import 'package:smartstay/views/chat/notifications_inbox_page.dart';
import 'package:smartstay/views/chat/public_profile_page.dart';
import 'package:smartstay/views/home/property_details_page.dart';

import '../navigation/navigator_screen.dart';

class MessagePage extends StatefulWidget {
  const MessagePage({super.key, this.onOpenAssistant});

  final Future<void> Function()? onOpenAssistant;

  @override
  State<MessagePage> createState() => _MessagePageState();
}

class _MessagePageState extends State<MessagePage> {
  final _fetchConversationsUseCase =
      InjectionContainer.I.chat.fetchConversationsUseCase;
  final _fetchRoommateChatsUseCase =
      InjectionContainer.I.colocation.fetchRoommateChatsUseCase;
  final _notificationUnreadCountUseCase =
      InjectionContainer.I.notification.unreadCountUseCase;
  final _getSavedSessionUseCase =
      InjectionContainer.I.auth.getSavedSessionUseCase;
  final TextEditingController _searchController = TextEditingController();

  bool _isLoading = true;
  String? _errorMessage;
  String _selectedTab = 'All';
  int? _currentUserId;
  int _notificationUnreadCount = 0;
  List<ChatConversationSummary> _conversations = const [];
  Timer? _refreshTimer;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
  _realtimeNotificationSub;

  @override
  void initState() {
    super.initState();
    _loadSession();
    _loadConversations();
    _loadNotificationUnreadCount();
    _attachRealtimeNotificationListener();
    _startRealtimeRefresh();
    _searchController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _realtimeNotificationSub?.cancel();
    _refreshTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSession() async {
    final session = await _getSavedSessionUseCase();
    if (!mounted) return;
    setState(() => _currentUserId = session?.userId);
  }

  Future<void> _loadConversations({bool withLoader = true}) async {
    if (withLoader) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final results = await Future.wait([
        _fetchConversationsUseCase(),
        _fetchRoommateChatsUseCase(),
      ]);
      final data = results[0] as List<ChatConversationSummary>;
      final roommateChats = results[1] as List<RoommateChatPreview>;
      final merged = [
        ...data,
        ...roommateChats.map(_mapRoommatePreviewToConversation),
      ]..sort((a, b) {
          final at = a.lastMessageAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bt = b.lastMessageAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bt.compareTo(at);
        });
      if (!mounted) return;
      setState(() {
        _conversations = merged;
        _errorMessage = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = ErrorFormatter.message(error);
      });
    } finally {
      if (mounted && withLoader) {
        setState(() => _isLoading = false);
      }
      _loadNotificationUnreadCount();
    }
  }

  ChatConversationSummary _mapRoommatePreviewToConversation(
    RoommateChatPreview chat,
  ) {
    return ChatConversationSummary(
      id: -chat.id,
      logementId: chat.postId,
      displayName: chat.peerName.trim().isEmpty ? 'Étudiant' : chat.peerName,
      lastMessage: chat.lastMessage.trim().isEmpty
          ? 'Commencez la conversation'
          : chat.lastMessage,
      lastMessageAt: chat.lastMessageAt,
      unreadCount: chat.unreadCount,
      roleLabel: 'Student',
      propertyTitle: 'Colocation',
      propertyPrice: '',
      propertyLocation: '',
      contactStatus: chat.contactStatus,
      otherUserId: chat.peerId,
      avatarUrl: chat.peerAvatarUrl,
      requestedByUserId: chat.requestedByUserId,
      studentProfileId: chat.peerProfileId,
      isRoommateChat: true,
      roommateChatId: chat.id,
      studentUserId: chat.peerId,
      isBlocked: chat.isBlocked,
      blockedByUserId: chat.blockedByUserId,
      blockedUserId: chat.blockedUserId,
    );
  }

  Future<void> _loadNotificationUnreadCount() async {
    try {
      final count = await _notificationUnreadCountUseCase();
      if (!mounted) return;
      setState(() => _notificationUnreadCount = count);
    } catch (_) {}
  }

  void _startRealtimeRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(const Duration(seconds: 20), (_) async {
      if (!mounted) return;
      await _loadConversations(withLoader: false);
      await _loadNotificationUnreadCount();
    });
  }

  Future<void> _attachRealtimeNotificationListener() async {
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
          .listen((_) async {
            if (!mounted) return;
            await _loadConversations(withLoader: false);
            await _loadNotificationUnreadCount();
          });
    } catch (_) {}
  }

  List<ChatConversationSummary> get _filteredConversations {
    final query = _searchController.text.trim().toLowerCase();

    return _conversations.where((chat) {
      final matchesSearch =
          chat.displayName.toLowerCase().contains(query) ||
          chat.lastMessage.toLowerCase().contains(query) ||
          chat.propertyTitle.toLowerCase().contains(query) ||
          chat.propertyLocation.toLowerCase().contains(query);

      final matchesTab =
          _selectedTab == 'All' ||
          (_selectedTab == 'Unread' && chat.unreadCount > 0) ||
          (_selectedTab == 'Pending' && chat.isPending);

      return matchesSearch && matchesTab;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final conversations = _filteredConversations;
    final totalUnread = _conversations.fold<int>(
      0,
      (total, item) => total + item.unreadCount,
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            _buildTopBar(),
            const SizedBox(height: 18),
            _buildHeader(),
            const SizedBox(height: 18),
            _buildSearchBar(),
            const SizedBox(height: 14),
            _buildTabs(),
            const SizedBox(height: 20),
            _buildSectionTitle(conversations.length, totalUnread),
            const SizedBox(height: 14),
            Expanded(child: _buildBody(conversations)),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(List<ChatConversationSummary> conversations) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const AppSpacingInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.forum_outlined,
                size: 46,
                color: AppColors.primary,
              ),
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const AppTextStyles.style(
                  color: AppColors.textDark,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: _loadConversations,
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      );
    }

    if (conversations.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadConversations,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [SizedBox(height: 80), _EmptyState()],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadConversations,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const AppSpacingInsets.symmetric(horizontal: 18),
        itemCount: conversations.length,
        separatorBuilder: (context, _) => const SizedBox(height: 14),
        itemBuilder: (context, index) {
          final chat = conversations[index];
          return _ChatCard(
            chat: chat,
            currentUserId: _currentUserId,
            onTap: () async {
              if (chat.isRoommateChat) {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => RoommateChatPage(
                      chatId: chat.roommateChatId ?? chat.id.abs(),
                      title: chat.displayName,
                      peerUserId: chat.otherUserId > 0 ? chat.otherUserId : null,
                      peerName: chat.displayName,
                      peerAvatarUrl: chat.avatarUrl,
                    ),
                  ),
                );
              } else {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChatConversationPage(chat: chat),
                  ),
                );
              }
              await _loadConversations();
            },
          );
        },
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const AppSpacingInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          _iconBox(
            child: InkWell(
              borderRadius: AppRadius.circular(16),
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
            'Chat',
            style: AppTextStyles.style(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
          const Spacer(),
          Row(
            children: [
              if (widget.onOpenAssistant != null) ...[
                _iconBox(
                  child: InkWell(
                    borderRadius: AppRadius.circular(16),
                    onTap: () async => await widget.onOpenAssistant!.call(),
                    child: const Center(
                      child: Icon(
                        Icons.smart_toy_outlined,
                        color: AppColors.textDark,
                        size: 22,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              _iconBox(
                child: InkWell(
                  borderRadius: AppRadius.circular(16),
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const NotificationsInboxPage(),
                      ),
                    );
                    await _loadNotificationUnreadCount();
                  },
                  child: Center(
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        const Icon(
                          Icons.notifications_rounded,
                          color: AppColors.textDark,
                          size: 22,
                        ),
                        if (_notificationUnreadCount > 0)
                          Positioned(
                            right: -6,
                            top: -6,
                            child: Container(
                              padding: const AppSpacingInsets.symmetric(
                                horizontal: 5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: AppRadius.circular(999),
                              ),
                              child: Text(
                                _notificationUnreadCount > 99
                                    ? '99+'
                                    : '$_notificationUnreadCount',
                                style: const AppTextStyles.style(
                                  color: AppColors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _iconBox(
                child: InkWell(
                  borderRadius: AppRadius.circular(16),
                  onTap: _loadConversations,
                  child: const Center(
                    child: Icon(
                      Icons.refresh_rounded,
                      color: AppColors.textDark,
                      size: 22,
                    ),
                  ),
                ),
              ),
            ],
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
        color: AppColors.white,
        borderRadius: AppRadius.circular(16),
        boxShadow: [
          AppShadows.custom(
            color: AppColors.black.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildHeader() {
    return const Padding(
      padding: AppSpacingInsets.symmetric(horizontal: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Messages',
            style: AppTextStyles.style(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
              height: 1.15,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Demandes de contact, conversations en attente et chats acceptés au même endroit.',
            style: AppTextStyles.style(
              fontSize: 14,
              color: AppColors.textGrey,
              height: 1.6,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const AppSpacingInsets.symmetric(horizontal: 18),
      child: Container(
        height: 58,
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: AppRadius.circular(20),
          boxShadow: [
            AppShadows.custom(
              color: AppColors.black.withValues(alpha: 0.05),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: TextField(
          controller: _searchController,
          decoration: InputDecoration(
            hintText: 'Rechercher une conversation...',
            hintStyle: AppTextStyles.style(
              color: AppColors.grey.shade400,
              fontWeight: FontWeight.w500,
            ),
            prefixIcon: Icon(
              Icons.search_rounded,
              color: AppColors.grey.shade500,
            ),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    onPressed: () => _searchController.clear(),
                    icon: Icon(
                      Icons.close_rounded,
                      color: AppColors.grey.shade500,
                    ),
                  )
                : Icon(
                    Icons.chat_bubble_outline_rounded,
                    color: AppColors.grey.shade400,
                  ),
            border: InputBorder.none,
            contentPadding: const AppSpacingInsets.symmetric(vertical: 18),
          ),
        ),
      ),
    );
  }

  Widget _buildTabs() {
    final tabs = const ['All', 'Unread', 'Pending'];

    return SizedBox(
      height: 46,
      child: ListView.separated(
        padding: const AppSpacingInsets.symmetric(horizontal: 18),
        scrollDirection: Axis.horizontal,
        itemCount: tabs.length,
        separatorBuilder: (context, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final tab = tabs[index];
          final isSelected = _selectedTab == tab;

          return GestureDetector(
            onTap: () => setState(() => _selectedTab = tab),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              padding: const AppSpacingInsets.symmetric(horizontal: 18),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.primary : AppColors.white,
                borderRadius: AppRadius.circular(14),
                boxShadow: [
                  AppShadows.custom(
                    color: isSelected
                        ? AppColors.primary.withValues(alpha: 0.22)
                        : AppColors.black.withValues(alpha: 0.03),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Center(
                child: Text(
                  tab,
                  style: AppTextStyles.style(
                    color: isSelected ? AppColors.white : AppColors.hexFF707070,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSectionTitle(int count, int unread) {
    return Padding(
      padding: const AppSpacingInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          const Text(
            'Conversations',
            style: AppTextStyles.style(
              fontSize: 23,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
          const Spacer(),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$count resultats',
                style: const AppTextStyles.style(
                  color: AppColors.textGrey,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              if (unread > 0)
                Text(
                  '$unread non lus',
                  style: const AppTextStyles.style(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class ChatConversationPage extends StatefulWidget {
  const ChatConversationPage({super.key, required this.chat});

  final ChatConversationSummary chat;

  @override
  State<ChatConversationPage> createState() => _ChatConversationPageState();
}

class _ChatConversationPageState extends State<ChatConversationPage> {
  final _fetchConversationUseCase =
      InjectionContainer.I.chat.fetchConversationUseCase;
  final _fetchMessagesUseCase = InjectionContainer.I.chat.fetchMessagesUseCase;
  final _markAllMessagesReadUseCase =
      InjectionContainer.I.chat.markAllMessagesReadUseCase;
  final _sendMessageUseCase = InjectionContainer.I.chat.sendMessageUseCase;
  final _sendImageMessageUseCase =
      InjectionContainer.I.chat.sendImageMessageUseCase;
  final _acceptContactRequestUseCase =
      InjectionContainer.I.chat.acceptContactRequestUseCase;
  final _rejectContactRequestUseCase =
      InjectionContainer.I.chat.rejectContactRequestUseCase;
  final _blockConversationUseCase =
      InjectionContainer.I.chat.blockConversationUseCase;
  final _unblockConversationUseCase =
      InjectionContainer.I.chat.unblockConversationUseCase;
  final _deleteMessageUseCase = InjectionContainer.I.chat.deleteMessageUseCase;
  final _getSavedSessionUseCase =
      InjectionContainer.I.auth.getSavedSessionUseCase;
  final _fetchPropertyByIdUseCase =
      InjectionContainer.I.property.fetchPropertyByIdUseCase;
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  bool _isLoading = true;
  bool _isSending = false;
  String? _errorMessage;
  int? _currentUserId;
  late ChatConversationSummary _chat;
  List<ChatMessageItem> _messages = const [];
  PickedImageData? _pendingAttachment;

  final List<String> _aiSuggestions = const [
    "Bonjour, merci d'avoir accepté ma demande.",
    "Puis-je organiser une visite demain ?",
    "Merci, pouvez-vous m'envoyer plus de détails ?",
    "Quels documents faut-il préparer ?",
    "Je confirme mon intérêt pour ce logement.",
  ];

  @override
  void initState() {
    super.initState();
    _chat = widget.chat;
    _loadSession();
    _loadMessages();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadSession() async {
    final session = await _getSavedSessionUseCase();
    if (!mounted) return;
    setState(() => _currentUserId = session?.userId);
  }

  Future<void> _loadMessages() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final conversation = await _fetchConversationUseCase(
        widget.chat.id,
      );
      final data = await _fetchMessagesUseCase(widget.chat.id);
      await _markAllMessagesReadUseCase(widget.chat.id);
      if (!mounted) return;
      setState(() {
        _chat = conversation;
        _messages = data;
      });
      _jumpToBottom();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = ErrorFormatter.message(error);
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if ((text.isEmpty && _pendingAttachment == null) ||
        _isSending ||
        !_chat.isAccepted ||
        _isBlockedByOther) {
      return;
    }

    setState(() => _isSending = true);

    try {
      final message = _pendingAttachment != null
          ? await _sendImageMessageUseCase(
              conversationId: _chat.id,
              bytes: _pendingAttachment!.bytes,
              fileName: _pendingAttachment!.fileName,
              mimeType: _pendingAttachment!.mimeType,
              text: text.isEmpty ? null : text,
            )
          : await _sendMessageUseCase(
              conversationId: _chat.id,
              text: text,
            );
      if (!mounted) return;
      setState(() {
        _messages = [..._messages, message];
        _messageController.clear();
        _pendingAttachment = null;
      });
      _jumpToBottom();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(ErrorFormatter.message(error))));
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  Future<void> _pickImageForMessage() async {
    if (_isSending || !_chat.isAccepted) {
      return;
    }

    final picked = await pickProfileImage();
    if (picked == null) {
      return;
    }

    if (!mounted) return;
    setState(() => _pendingAttachment = picked);
  }

  void _jumpToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  bool get _canRespondToRequest =>
      _chat.isPending &&
      _currentUserId != null &&
      _chat.requestedByUserId != _currentUserId;

  bool get _isCurrentUserStudent =>
      (_currentUserId != null &&
          _chat.studentUserId != null &&
          _currentUserId == _chat.studentUserId) ||
      (_currentUserId == null && _chat.roleLabel == 'Owner');

  String get _otherProfileType => _isCurrentUserStudent ? 'owner' : 'student';

  bool get _isBlockedByMe =>
      _chat.isBlocked &&
      _currentUserId != null &&
      _chat.blockedByUserId == _currentUserId;

  bool get _isBlockedByOther =>
      _chat.isBlocked &&
      _currentUserId != null &&
      _chat.blockedUserId == _currentUserId;

  int get _resolvedOtherUserId => _chat.roleLabel == 'Owner'
      ? (_chat.ownerUserId ?? _chat.otherUserId)
      : _chat.roleLabel == 'Student'
      ? (_chat.studentUserId ?? _chat.otherUserId)
      : _chat.otherUserId;

  Future<void> _acceptRequest() async {
    try {
      final updated = await _acceptContactRequestUseCase(
        conversationId: _chat.id,
      );
      if (!mounted) return;
      setState(() => _chat = updated);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Demande acceptée')));
      await _loadMessages();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(ErrorFormatter.message(error))));
    }
  }

  Future<void> _rejectRequest() async {
    try {
      final updated = await _rejectContactRequestUseCase(
        conversationId: _chat.id,
      );
      if (!mounted) return;
      setState(() => _chat = updated);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Demande refusée')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(ErrorFormatter.message(error))));
    }
  }

  void _openAiSuggestions() {
    if (!_chat.isAccepted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Le chat sera actif après acceptation de la demande.'),
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return Padding(
          padding: const AppSpacingInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 5,
                decoration: BoxDecoration(
                  color: AppColors.grey.shade300,
                  borderRadius: AppRadius.circular(100),
                ),
              ),
              const SizedBox(height: 18),
              const Row(
                children: [
                  Icon(Icons.auto_awesome_rounded, color: AppColors.primary),
                  SizedBox(width: 8),
                  Text(
                    'Suggestions IA',
                    style: AppTextStyles.style(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textDark,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              ..._aiSuggestions.map((suggestion) {
                return Padding(
                  padding: const AppSpacingInsets.only(bottom: 10),
                  child: GestureDetector(
                    onTap: () {
                      Navigator.pop(context);
                      setState(() {
                        _messageController.text = suggestion;
                        _messageController
                            .selection = TextSelection.fromPosition(
                          TextPosition(offset: _messageController.text.length),
                        );
                      });
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const AppSpacingInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.hexFFF7F8FC,
                        borderRadius: AppRadius.circular(16),
                      ),
                      child: Text(
                        suggestion,
                        style: const AppTextStyles.style(
                          fontSize: 14,
                          color: AppColors.textDark,
                          fontWeight: FontWeight.w500,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openOtherProfile() async {
    final userId = _resolvedOtherUserId;
    if (userId <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil indisponible pour le moment')),
      );
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PublicProfilePage(
          userId: _resolvedOtherUserId,
          conversationId: _chat.id,
          reviewedUserId: _resolvedOtherUserId,
          profileType: _otherProfileType,
        ),
      ),
    );
  }

  Future<void> _openPropertyDetails() async {
    if (_chat.logementId <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Logement indisponible pour le moment')),
      );
      return;
    }

    try {
      final property = await _fetchPropertyByIdUseCase(
        _chat.logementId,
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => DetailsPage(property: property)),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(ErrorFormatter.message(error))));
    }
  }

  Future<void> _toggleConversationBlock() async {
    try {
      final updated = _isBlockedByMe
          ? await _unblockConversationUseCase(_chat.id)
          : await _blockConversationUseCase(_chat.id);
      if (!mounted) return;
      setState(() => _chat = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isBlockedByMe ? 'Utilisateur debloque' : 'Utilisateur bloque',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(ErrorFormatter.message(error))));
    }
  }

  Future<void> _deleteMessage(ChatMessageItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer le message'),
        content: const Text('Voulez-vous supprimer ce message ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _deleteMessageUseCase(
        conversationId: _chat.id,
        messageId: item.id,
      );
      if (!mounted) return;
      setState(() => _messages = _messages.where((m) => m.id != item.id).toList());
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Message supprime')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(ErrorFormatter.message(error))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final chat = _chat;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            Padding(
              padding: const AppSpacingInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  _circleIcon(
                    icon: Icons.arrow_back_ios_new_rounded,
                    onTap: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GestureDetector(
                      onTap: _openOtherProfile,
                      behavior: HitTestBehavior.opaque,
                      child: Row(
                        children: [
                          _Avatar(
                            imageUrl: chat.avatarUrl,
                            name: chat.displayName,
                            size: 48,
                            radius: 16,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  chat.displayName,
                                  style: const AppTextStyles.style(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textDark,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  chat.roleLabel,
                                  style: const AppTextStyles.style(
                                    fontSize: 12,
                                    color: AppColors.textGrey,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  _circleIcon(
                    icon: Icons.person_outline_rounded,
                    onTap: _openOtherProfile,
                  ),
                  const SizedBox(width: 8),
                  _circleIcon(
                    icon: Icons.refresh_rounded,
                    onTap: _loadMessages,
                  ),
                  const SizedBox(width: 8),
                  PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'toggle_block') {
                        _toggleConversationBlock();
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem<String>(
                        value: 'toggle_block',
                        child: Text(_isBlockedByMe ? 'Debloquer' : 'Bloquer'),
                      ),
                    ],
                    child: Container(
                      height: 46,
                      width: 46,
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: AppRadius.circular(16),
                        boxShadow: [
                          AppShadows.custom(
                            color: AppColors.black.withValues(alpha: 0.05),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.more_vert_rounded,
                        color: AppColors.textDark,
                        size: 21,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _buildPropertyCard(chat),
            if (chat.isPending) ...[
              const SizedBox(height: 12),
              _buildPendingBanner(),
            ],
            if (_isBlockedByOther || _isBlockedByMe) ...[
              const SizedBox(height: 12),
              Padding(
                padding: const AppSpacingInsets.symmetric(horizontal: 18),
                child: Container(
                  width: double.infinity,
                  padding: const AppSpacingInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.hexFFFFF3D6,
                    borderRadius: AppRadius.circular(16),
                    border: Border.all(color: AppColors.hexFFFFD18B),
                  ),
                  child: Text(
                    _isBlockedByOther
                        ? 'Vous etes bloque dans cette conversation.'
                        : 'Vous avez bloque cet utilisateur.',
                    style: const AppTextStyles.style(
                      color: AppColors.hexFFB36B00,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            Expanded(child: _buildMessages()),
            _buildBottomBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildPendingBanner() {
    final sentByMe = _chat.requestedByUserId == _currentUserId;
    final helperText = sentByMe
        ? 'Ta demande est en attente. Le propriétaire peut maintenant accepter ou refuser.'
        : 'Tu as reçu une demande. Consulte le profil de l’étudiant puis accepte ou refuse.';

    return Padding(
      padding: const AppSpacingInsets.symmetric(horizontal: 18),
      child: Container(
        width: double.infinity,
        padding: const AppSpacingInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.hexFFFFF6E6,
          borderRadius: AppRadius.circular(20),
          border: Border.all(color: AppColors.hexFFFFD18B),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Invitation de contact',
              style: AppTextStyles.style(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              (_chat.contactRequestMessage ?? '').trim().isNotEmpty
                  ? _chat.contactRequestMessage!
                  : 'Aucun message ajouté.',
              style: const AppTextStyles.style(height: 1.5),
            ),
            const SizedBox(height: 10),
            Text(
              helperText,
              style: const AppTextStyles.style(
                color: AppColors.textGrey,
                fontSize: 12.5,
                height: 1.45,
              ),
            ),
            if (_canRespondToRequest) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _rejectRequest,
                      child: const Text('Refuser'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _acceptRequest,
                      child: const Text('Accepter'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMessages() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const AppSpacingInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: AppColors.primary,
                size: 42,
              ),
              const SizedBox(height: 14),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const AppTextStyles.style(
                  color: AppColors.textDark,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: _loadMessages,
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      );
    }

    if (_messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const AppSpacingInsets.symmetric(horizontal: 28),
          child: Text(
            _chat.isAccepted
                ? 'Aucun message pour le moment. Lance la conversation juste en dessous.'
                : 'Le chat sera disponible après acceptation de la demande.',
            textAlign: TextAlign.center,
            style: const AppTextStyles.style(
              color: AppColors.textGrey,
              fontWeight: FontWeight.w600,
              height: 1.6,
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      physics: const BouncingScrollPhysics(),
      padding: const AppSpacingInsets.symmetric(horizontal: 18),
      itemCount: _messages.length,
      itemBuilder: (context, index) {
        final item = _messages[index];
        final isMe = item.isMine;

        return Align(
          alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
          child: GestureDetector(
            onLongPress: isMe ? () => _deleteMessage(item) : null,
            child: Container(
              margin: const AppSpacingInsets.only(bottom: 12),
              padding: const AppSpacingInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.76,
              ),
              decoration: BoxDecoration(
                color: isMe ? AppColors.primary : AppColors.white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(isMe ? 18 : 6),
                  bottomRight: Radius.circular(isMe ? 6 : 18),
                ),
                boxShadow: [
                  AppShadows.custom(
                    color: AppColors.black.withValues(alpha: 0.04),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: item.hasAttachment
                  ? _buildFileBubble(item, isMe)
                  : _buildTextBubble(item, isMe),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPropertyCard(ChatConversationSummary chat) {
    return Padding(
      padding: const AppSpacingInsets.symmetric(horizontal: 18),
      child: InkWell(
        onTap: _openPropertyDetails,
        borderRadius: AppRadius.circular(22),
        child: Container(
          padding: const AppSpacingInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: AppRadius.circular(22),
            boxShadow: [
              AppShadows.custom(
                color: AppColors.black.withValues(alpha: 0.04),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                height: 58,
                width: 58,
                decoration: BoxDecoration(
                  color: AppColors.hexFFF1F4FF,
                  borderRadius: AppRadius.circular(18),
                ),
                child: const Icon(
                  Icons.home_work_rounded,
                  color: AppColors.primary,
                  size: 28,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      chat.propertyTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const AppTextStyles.style(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${chat.propertyLocation} • ${chat.propertyPrice}',
                      style: const AppTextStyles.style(
                        fontSize: 12.5,
                        color: AppColors.textGrey,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Voir le profil du logement',
                      style: AppTextStyles.style(
                        fontSize: 12,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              const Icon(
                Icons.open_in_new_rounded,
                color: AppColors.primary,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextBubble(ChatMessageItem item, bool isMe) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if ((item.text ?? '').trim().isNotEmpty)
          Text(
            item.text!,
            style: AppTextStyles.style(
              fontSize: 13.5,
              height: 1.5,
              color: isMe ? AppColors.white : AppColors.textDark,
              fontWeight: FontWeight.w500,
            ),
          ),
        const SizedBox(height: 6),
        Text(
          item.timeLabel,
          style: AppTextStyles.style(
            fontSize: 10.5,
            color: isMe
                ? AppColors.white.withValues(alpha: 0.75)
                : AppColors.grey.shade500,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildFileBubble(ChatMessageItem item, bool isMe) {
    final isImage = _isImageAttachment(item);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isImage && item.attachmentUrl != null) ...[
          GestureDetector(
            onTap: () =>
                _openImagePreview(item.attachmentUrl!, item.attachmentName),
            child: ClipRRect(
              borderRadius: AppRadius.circular(14),
              child: Image.network(
                item.attachmentUrl!,
                height: 170,
                width: 220,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _buildAttachmentHeader(item, isMe),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ] else
          _buildAttachmentHeader(item, isMe),
        if ((item.text ?? '').trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            item.text!,
            style: AppTextStyles.style(
              fontSize: 12.5,
              height: 1.5,
              color: isMe
                  ? AppColors.white.withValues(alpha: 0.92)
                  : AppColors.grey.shade700,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
        const SizedBox(height: 6),
        Text(
          item.timeLabel,
          style: AppTextStyles.style(
            fontSize: 10.5,
            color: isMe
                ? AppColors.white.withValues(alpha: 0.75)
                : AppColors.grey.shade500,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildAttachmentHeader(ChatMessageItem item, bool isMe) {
    final isImage = _isImageAttachment(item);
    return Row(
      children: [
        Container(
          height: 38,
          width: 38,
          decoration: BoxDecoration(
            color: isMe
                ? AppColors.white.withValues(alpha: 0.18)
                : AppColors.hexFFF1F4FF,
            borderRadius: AppRadius.circular(12),
          ),
          child: Icon(
            isImage ? Icons.image_rounded : Icons.picture_as_pdf_rounded,
            color: isMe ? AppColors.white : AppColors.primary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            item.attachmentName ?? 'piece_jointe',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.style(
              fontSize: 13.5,
              color: isMe ? AppColors.white : AppColors.textDark,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  bool _isImageAttachment(ChatMessageItem item) {
    final name = item.attachmentName?.toLowerCase() ?? '';
    return name.endsWith('.png') ||
        name.endsWith('.jpg') ||
        name.endsWith('.jpeg') ||
        name.endsWith('.webp');
  }

  void _openImagePreview(String imageUrl, String? attachmentName) {
    showDialog<void>(
      context: context,
      barrierColor: AppColors.black.withValues(alpha: 0.9),
      builder: (context) {
        return Dialog(
          backgroundColor: AppColors.transparent,
          insetPadding: const AppSpacingInsets.all(24),
          child: Stack(
            children: [
              InteractiveViewer(
                minScale: 0.8,
                maxScale: 4,
                child: ClipRRect(
                  borderRadius: AppRadius.circular(24),
                  child: Image.network(
                    imageUrl,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => Container(
                      padding: const AppSpacingInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: AppRadius.circular(24),
                      ),
                      child: const Text('Impossible de charger cette image'),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 12,
                right: 12,
                child: Material(
                  color: AppColors.black.withValues(alpha: 0.45),
                  borderRadius: AppRadius.circular(999),
                  child: InkWell(
                    borderRadius: AppRadius.circular(999),
                    onTap: () => Navigator.of(context).pop(),
                    child: const Padding(
                      padding: AppSpacingInsets.all(10),
                      child: Icon(Icons.close_rounded, color: AppColors.white),
                    ),
                  ),
                ),
              ),
              if ((attachmentName ?? '').trim().isNotEmpty)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 16,
                  child: Container(
                    padding: const AppSpacingInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.black.withValues(alpha: 0.5),
                      borderRadius: AppRadius.circular(16),
                    ),
                    child: Text(
                      attachmentName!,
                      textAlign: TextAlign.center,
                      style: const AppTextStyles.style(
                        color: AppColors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const AppSpacingInsets.fromLTRB(18, 12, 18, 18),
      decoration: BoxDecoration(
        color: AppColors.background,
        boxShadow: [
          AppShadows.custom(
            color: AppColors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_pendingAttachment != null)
            Container(
              margin: const AppSpacingInsets.only(bottom: 12),
              padding: const AppSpacingInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: AppRadius.circular(20),
                border: Border.all(color: AppColors.hexFFE7ECF5),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: AppRadius.circular(14),
                    child: Image.memory(
                      _pendingAttachment!.bytes,
                      height: 54,
                      width: 54,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        height: 54,
                        width: 54,
                        color: AppColors.hexFFF1F4FF,
                        child: const Icon(
                          Icons.image_rounded,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Photo prête à envoyer',
                          style: AppTextStyles.style(
                            fontWeight: FontWeight.w800,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _pendingAttachment!.fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const AppTextStyles.style(
                            color: AppColors.textGrey,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(() => _pendingAttachment = null),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              GestureDetector(
                onTap: _openAiSuggestions,
                child: Container(
                  height: 58,
                  width: 58,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.hexFFF4E8FF, AppColors.hexFFE6F0FF],
                    ),
                    borderRadius: AppRadius.circular(20),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: AppColors.primary,
                    size: 22,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  height: 64,
                  padding: const AppSpacingInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: AppRadius.circular(20),
                    border: Border.all(color: AppColors.hexFFE7ECF5),
                    boxShadow: [
                      AppShadows.custom(
                        color: AppColors.black.withValues(alpha: 0.04),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: _chat.isAccepted && !_isBlockedByOther
                            ? _pickImageForMessage
                            : null,
                        child: Container(
                          height: 42,
                          width: 42,
                          decoration: BoxDecoration(
                            color: _chat.isAccepted && !_isBlockedByOther
                                ? AppColors.hexFFF1F4FF
                                : AppColors.hexFFF4F4F4,
                            borderRadius: AppRadius.circular(14),
                          ),
                          child: Icon(
                            _pendingAttachment == null
                                ? Icons.image_outlined
                                : Icons.check_circle_rounded,
                            color: _chat.isAccepted && !_isBlockedByOther
                                ? AppColors.primary
                                : AppColors.hint,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _messageController,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _sendMessage(),
                          enabled: _chat.isAccepted && !_isBlockedByOther,
                          decoration: InputDecoration(
                            hintText: _isBlockedByOther
                                ? 'Conversation bloquee'
                                : _chat.isAccepted
                                ? _pendingAttachment == null
                                      ? 'Ecrire un message...'
                                      : 'Ajouter un texte à la photo...'
                                : 'En attente d’acceptation...',
                            border: InputBorder.none,
                            hintStyle: AppTextStyles.style(
                              color: AppColors.grey.shade500,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: _isSending || !_chat.isAccepted || _isBlockedByOther
                    ? null
                    : _sendMessage,
                child: Container(
                  height: 58,
                  width: 58,
                  decoration: BoxDecoration(
                    color: _isSending || !_chat.isAccepted || _isBlockedByOther
                        ? AppColors.hint
                        : AppColors.primary,
                    borderRadius: AppRadius.circular(20),
                    boxShadow: [
                      AppShadows.custom(
                        color: AppColors.primary.withValues(alpha: 0.24),
                        blurRadius: 14,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: _isSending
                      ? const Padding(
                          padding: AppSpacingInsets.all(16),
                          child: CircularProgressIndicator(
                            color: AppColors.white,
                            strokeWidth: 2.2,
                          ),
                        )
                      : const Icon(
                          Icons.send_rounded,
                          color: AppColors.white,
                          size: 22,
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _circleIcon({required IconData icon, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.circular(100),
      child: Container(
        height: 46,
        width: 46,
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: AppRadius.circular(16),
          boxShadow: [
            AppShadows.custom(
              color: AppColors.black.withValues(alpha: 0.05),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Icon(icon, color: AppColors.textDark, size: 21),
      ),
    );
  }
}

class _ChatCard extends StatelessWidget {
  const _ChatCard({
    required this.chat,
    required this.currentUserId,
    required this.onTap,
  });

  final ChatConversationSummary chat;
  final int? currentUserId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final subtitle = chat.isPending
        ? (chat.requestedByUserId == currentUserId
              ? 'Demande envoyée'
              : 'Demande en attente')
        : chat.lastMessage;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const AppSpacingInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: AppRadius.circular(24),
          boxShadow: [
            AppShadows.custom(
              color: AppColors.black.withValues(alpha: 0.05),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            _Avatar(
              imageUrl: chat.avatarUrl,
              name: chat.displayName,
              size: 64,
              radius: 20,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          chat.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const AppTextStyles.style(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.hexFF242424,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _formatConversationTime(chat.lastMessageAt),
                        style: AppTextStyles.style(
                          fontSize: 11.5,
                          color: AppColors.grey.shade500,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Container(
                        padding: const AppSpacingInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.hexFFF1F4FF,
                          borderRadius: AppRadius.circular(10),
                        ),
                        child: Text(
                          chat.roleLabel,
                          style: const AppTextStyles.style(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          chat.propertyTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const AppTextStyles.style(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textGrey,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const AppTextStyles.style(
                      fontSize: 13.5,
                      color: AppColors.textDark,
                      fontWeight: FontWeight.w500,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            if (chat.isPending) ...[
              const SizedBox(width: 10),
              Container(
                padding: const AppSpacingInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.hexFFFFF3D6,
                  borderRadius: AppRadius.circular(999),
                ),
                child: const Text(
                  'Pending',
                  style: AppTextStyles.style(
                    color: AppColors.hexFFB36B00,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
            if (chat.unreadCount > 0) ...[
              const SizedBox(width: 10),
              Container(
                padding: const AppSpacingInsets.symmetric(
                  horizontal: 8,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: AppRadius.circular(999),
                ),
                child: Text(
                  '${chat.unreadCount}',
                  style: const AppTextStyles.style(
                    color: AppColors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatConversationTime(DateTime? date) {
    if (date == null) return '';
    final local = date.toLocal();
    final now = DateTime.now();
    if (local.year == now.year &&
        local.month == now.month &&
        local.day == now.day) {
      final hour = local.hour.toString().padLeft(2, '0');
      final minute = local.minute.toString().padLeft(2, '0');
      return '$hour:$minute';
    }
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    return '$day/$month';
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({
    required this.imageUrl,
    required this.name,
    required this.size,
    required this.radius,
  });

  final String? imageUrl;
  final String name;
  final double size;
  final double radius;

  String _getInitials(String value) {
    final parts = value.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return value.isNotEmpty ? value.substring(0, 1).toUpperCase() : 'S';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: size,
      width: size,
      decoration: BoxDecoration(
        borderRadius: AppRadius.circular(radius),
        gradient: const LinearGradient(
          colors: [AppColors.hexFFDFE8FF, AppColors.hexFFF1F4FF],
        ),
      ),
      child: imageUrl != null && imageUrl!.isNotEmpty
          ? ClipRRect(
              borderRadius: AppRadius.circular(radius),
              child: Image.network(
                imageUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Center(
                  child: Text(
                    _getInitials(name),
                    style: AppTextStyles.style(
                      fontWeight: FontWeight.w800,
                      fontSize: size * 0.28,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
            )
          : Center(
              child: Text(
                _getInitials(name),
                style: AppTextStyles.style(
                  fontWeight: FontWeight.w800,
                  fontSize: size * 0.28,
                  color: AppColors.primary,
                ),
              ),
            ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        margin: const AppSpacingInsets.symmetric(horizontal: 30),
        padding: const AppSpacingInsets.symmetric(horizontal: 20, vertical: 28),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: AppRadius.circular(22),
          boxShadow: [
            AppShadows.custom(
              color: AppColors.black.withValues(alpha: 0.04),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.forum_outlined,
              size: 46,
              color: AppColors.grey.shade400,
            ),
            const SizedBox(height: 14),
            const Text(
              'Aucune conversation trouvee',
              style: AppTextStyles.style(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Une demande de contact ou un chat accepté apparaîtra ici.',
              textAlign: TextAlign.center,
              style: AppTextStyles.style(
                fontSize: 13,
                color: AppColors.textGrey,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
