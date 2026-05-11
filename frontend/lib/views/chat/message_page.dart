import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/utils/error_formatter.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/utils/image_picker_service.dart';
import 'package:smartstay/model/colocation/domain/entities/colocation_models.dart';
import 'package:smartstay/model/chat/domain/entities/chat_models.dart';
import 'package:smartstay/services/realtime_presence_service.dart';
import 'package:smartstay/services/presence_manager.dart';
import 'package:smartstay/views/colocation/roommate_chat_page.dart';
import 'package:smartstay/views/chat/notifications_inbox_page.dart';
import 'package:smartstay/views/chat/public_profile_page.dart';
import 'package:smartstay/views/home/property_details_page.dart';
import 'package:url_launcher/url_launcher.dart';

import '../navigation/navigator_screen.dart';

class MessagePage extends StatefulWidget {
  const MessagePage({super.key, this.onOpenAssistant});

  final Future<void> Function()? onOpenAssistant;

  @override
  State<MessagePage> createState() => _MessagePageState();
}

class _MessagePageState extends State<MessagePage> with WidgetsBindingObserver {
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
  RealtimePresenceService get _realtimePresenceService =>
      PresenceManager().service ?? RealtimePresenceService();
  final Map<int, PresenceSnapshot> _livePresenceByUserId = {};
  final Map<int, StreamSubscription<PresenceSnapshot>> _presenceSubscriptions =
      {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadSession();
    _loadConversations();
    _loadNotificationUnreadCount();
    _startRealtimeRefresh();
    _searchController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refreshTimer?.cancel();
    for (final subscription in _presenceSubscriptions.values) {
      unawaited(subscription.cancel());
    }
    _presenceSubscriptions.clear();
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_loadConversations(withLoader: false));
    }
  }

  Future<void> _loadSession() async {
    final session = await _getSavedSessionUseCase();
    if (!mounted) return;
    final userId = session?.userId;
    setState(() => _currentUserId = userId);
  }

  Future<void> _loadConversations({bool withLoader = true}) async {
    if (withLoader) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final session = await _getSavedSessionUseCase();
      final isStudent = session?.isStudent == true;

      final data = await _fetchConversationsUseCase();
      List<RoommateChatPreview> roommateChats = const [];
      if (isStudent) {
        try {
          roommateChats = await _fetchRoommateChatsUseCase();
        } catch (_) {
          // Keep chat page usable even if student-only colocation chats fail.
          roommateChats = const [];
        }
      }
      final roommatePresence = await _fetchPresenceByUserIds(
        roommateChats.map((chat) => chat.peerId).toList(),
      );
      final merged =
          [
            ...data,
            ...roommateChats.map(
              (chat) => _mapRoommatePreviewToConversation(
                chat,
                roommatePresence[chat.peerId],
              ),
            ),
          ]..sort((a, b) {
            final at =
                a.lastMessageAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            final bt =
                b.lastMessageAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            return bt.compareTo(at);
          });
      final withLivePresence = merged
          .map((chat) => _applyLivePresence(chat))
          .toList();
      if (!mounted) return;
      setState(() {
        _conversations = withLivePresence;
        _errorMessage = null;
      });
      _syncPresenceSubscriptions(withLivePresence);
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
    _PresenceSnapshot? presence,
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
      isOnline: presence?.isOnline ?? false,
      lastSeenAt: presence?.lastSeenAt,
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

  Future<Map<int, _PresenceSnapshot>> _fetchPresenceByUserIds(
    List<int> userIds,
  ) async {
    final ids = userIds.where((id) => id > 0).toSet().toList();
    if (ids.isEmpty) return const {};

    try {
      final session = await _getSavedSessionUseCase();
      final token = session?.token;
      final response = await http.post(
        Uri.parse(AppSetting.apiUrl('/presence/batch')),
        headers: {
          if (token != null && token.trim().isNotEmpty)
            'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({'userIds': ids}),
      );

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return const {};
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return const {};

      final items = decoded['data'];
      if (items is! List) return const {};

      final presenceByUser = <int, _PresenceSnapshot>{};
      for (final item in items.whereType<Map<String, dynamic>>()) {
        final userId = item['userId'];
        final parsedUserId = userId is int
            ? userId
            : int.tryParse(userId?.toString() ?? '') ?? 0;
        if (parsedUserId <= 0) continue;

        final lastSeenText = item['lastSeen']?.toString();
        presenceByUser[parsedUserId] = _PresenceSnapshot(
          isOnline: item['isOnline'] == true,
          lastSeenAt: lastSeenText == null || lastSeenText.isEmpty
              ? null
              : DateTime.tryParse(lastSeenText),
        );
      }

      return presenceByUser;
    } catch (_) {
      return const {};
    }
  }

  ChatConversationSummary _applyLivePresence(ChatConversationSummary chat) {
    final presence = _livePresenceByUserId[chat.otherUserId];
    if (presence == null) return chat;
    return _copyConversationWithPresence(chat, presence);
  }

  void _syncPresenceSubscriptions(List<ChatConversationSummary> conversations) {
    final userIds = conversations
        .map((chat) => chat.otherUserId)
        .where((userId) => userId > 0)
        .toSet();

    final staleUserIds = _presenceSubscriptions.keys
        .where((userId) => !userIds.contains(userId))
        .toList();
    for (final userId in staleUserIds) {
      unawaited(_presenceSubscriptions.remove(userId)?.cancel());
      _livePresenceByUserId.remove(userId);
    }

    for (final userId in userIds) {
      if (_presenceSubscriptions.containsKey(userId)) continue;

      _presenceSubscriptions[userId] = _realtimePresenceService
          .watchUser(userId)
          .listen((presence) {
            if (!mounted) return;
            setState(() {
              _livePresenceByUserId[userId] = presence;
              _conversations = _conversations
                  .map(
                    (chat) => chat.otherUserId == userId
                        ? _copyConversationWithPresence(chat, presence)
                        : chat,
                  )
                  .toList();
            });
          }, onError: (_) {});
    }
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
                      peerUserId: chat.otherUserId > 0
                          ? chat.otherUserId
                          : null,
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
      height: 46,
      width: 46,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(14),
        border: Border.all(color: AppColors.hexFFE5E7EB),
        boxShadow: [
          AppShadows.custom(
            color: AppColors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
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
              fontSize: 31,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
              letterSpacing: -0.25,
              height: 1.1,
            ),
          ),
          SizedBox(height: 7),
          Text(
            'Demandes de contact, conversations en attente et chats acceptés au même endroit.',
            style: AppTextStyles.style(
              fontSize: 13.6,
              color: AppColors.textGrey,
              height: 1.55,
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
        height: 56,
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: AppRadius.circular(18),
          border: Border.all(color: AppColors.hexFFE5E7EB),
          boxShadow: [
            AppShadows.custom(
              color: AppColors.black.withValues(alpha: 0.03),
              blurRadius: 11,
              offset: const Offset(0, 5),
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
              fontSize: 14.2,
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
            contentPadding: const AppSpacingInsets.symmetric(vertical: 16),
          ),
        ),
      ),
    );
  }

  Widget _buildTabs() {
    final tabs = const ['All', 'Unread', 'Pending'];

    return SizedBox(
      height: 44,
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
              padding: const AppSpacingInsets.symmetric(horizontal: 17),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.primary : AppColors.white,
                borderRadius: AppRadius.circular(13),
                border: Border.all(
                  color: isSelected ? AppColors.primary : AppColors.hexFFE5E7EB,
                ),
                boxShadow: [
                  AppShadows.custom(
                    color: isSelected
                        ? AppColors.primary.withValues(alpha: 0.2)
                        : AppColors.black.withValues(alpha: 0.02),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Center(
                child: Text(
                  tab,
                  style: AppTextStyles.style(
                    color: isSelected ? AppColors.white : AppColors.hexFF707070,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.6,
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
              fontSize: 25,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
              letterSpacing: -0.2,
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
  _PendingAttachment? _pendingAttachment;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _otherTypingSub;
  StreamSubscription<PresenceSnapshot>? _otherPresenceSub;
  Timer? _typingDebounceTimer;
  bool _otherIsTyping = false;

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
    _messageController.addListener(_onComposerChanged);
    _loadSession();
    _loadMessages();
    _startOtherTypingListener();
    _startOtherPresenceListener();
  }

  @override
  void dispose() {
    _otherTypingSub?.cancel();
    _otherPresenceSub?.cancel();
    _typingDebounceTimer?.cancel();
    unawaited(_writeTypingState(false));
    _messageController.removeListener(_onComposerChanged);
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
      final conversation = await _fetchConversationUseCase(widget.chat.id);
      final data = await _fetchMessagesUseCase(widget.chat.id);
      await _markAllMessagesReadUseCase(widget.chat.id);
      final normalized = _normalizeConversationMessages(conversation, data);
      if (!mounted) return;
      setState(() {
        _chat = conversation;
        _messages = normalized;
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
          : await _sendMessageUseCase(conversationId: _chat.id, text: text);
      if (!mounted) return;
      setState(() {
        _messages = [..._messages, message];
        _messageController.clear();
        _pendingAttachment = null;
      });
      unawaited(_writeTypingState(false));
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
    setState(
      () => _pendingAttachment = _PendingAttachment(
        bytes: picked.bytes,
        fileName: picked.fileName,
        mimeType: picked.mimeType,
        kind: _PendingAttachmentKind.image,
      ),
    );
  }

  void _startOtherTypingListener() {
    final otherId = _chat.otherUserId;
    if (_chat.id <= 0 || otherId <= 0) return;
    _otherTypingSub?.cancel();
    _otherTypingSub = FirebaseFirestore.instance
        .collection('typing')
        .doc('${_chat.id}')
        .collection('users')
        .doc('$otherId')
        .snapshots()
        .listen((snapshot) {
          if (!mounted || !snapshot.exists) return;
          final data = snapshot.data() ?? const {};
          final isTyping = data['isTyping'] == true;
          final updatedAt = (data['updatedAt'] as Timestamp?)?.toDate();
          final fresh =
              updatedAt != null &&
              DateTime.now().difference(updatedAt.toLocal()).inSeconds <= 6;
          setState(() => _otherIsTyping = isTyping && fresh);
        });
  }

  void _startOtherPresenceListener() {
    final otherId = _chat.otherUserId;
    if (otherId <= 0) return;

    _otherPresenceSub?.cancel();
    _otherPresenceSub = (PresenceManager().service ?? RealtimePresenceService())
        .watchUser(otherId)
        .listen((presence) {
          if (!mounted) return;
          setState(() {
            _chat = _copyConversationWithPresence(_chat, presence);
          });
        }, onError: (_) {});
  }

  void _onComposerChanged() {
    final text = _messageController.text.trim();
    if (text.isEmpty) {
      _typingDebounceTimer?.cancel();
      unawaited(_writeTypingState(false));
      return;
    }
    unawaited(_writeTypingState(true));
    _typingDebounceTimer?.cancel();
    _typingDebounceTimer = Timer(const Duration(seconds: 2), () {
      unawaited(_writeTypingState(false));
    });
  }

  Future<void> _writeTypingState(bool isTyping) async {
    if (_chat.id <= 0) return;
    final userId = _currentUserId;
    if (userId == null || userId <= 0) return;
    try {
      await FirebaseFirestore.instance
          .collection('typing')
          .doc('${_chat.id}')
          .collection('users')
          .doc('$userId')
          .set({
            'isTyping': isTyping,
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
    } catch (_) {}
  }

  String get _otherPresenceLabel {
    if (_chat.isReallyOnline) return 'En ligne';
    final seenAt = _chat.lastSeenAt;
    if (seenAt == null) return 'Hors ligne';
    final diff = DateTime.now().toUtc().difference(seenAt.toUtc()).abs();
    if (diff.inMinutes < 1) return 'En ligne à l’instant';
    if (diff.inMinutes < 60) return 'En ligne il y a ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'En ligne il y a ${diff.inHours} h';
    if (diff.inDays < 7) return 'En ligne il y a ${diff.inDays} j';
    final day = seenAt.day.toString().padLeft(2, '0');
    final month = seenAt.month.toString().padLeft(2, '0');
    return 'En ligne le $day/$month';
  }

  Future<void> _pickAudioForMessage() async {
    if (_isSending || !_chat.isAccepted) return;
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['mp3', 'm4a', 'wav', 'ogg', 'aac'],
      withData: true,
    );
    final files = result?.files;
    if (files == null || files.isEmpty) return;
    final picked = files.first;
    if (picked.bytes == null || picked.name.trim().isEmpty) return;
    if (!mounted) return;
    setState(
      () => _pendingAttachment = _PendingAttachment(
        bytes: picked.bytes!,
        fileName: picked.name,
        mimeType: picked.extension != null ? 'audio/${picked.extension}' : null,
        kind: _PendingAttachmentKind.audio,
      ),
    );
  }

  Future<void> _sendCurrentLocation() async {
    if (_isSending || !_chat.isAccepted || _isBlockedByOther) return;
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        throw Exception('Active la localisation sur ton téléphone.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('Permission localisation refusée.');
      }

      final pos = await Geolocator.getCurrentPosition();
      final url = 'https://maps.google.com/?q=${pos.latitude},${pos.longitude}';
      await _sendMessageUseCase(
        conversationId: _chat.id,
        text: 'Localisation partagée: $url',
      );
      await _loadMessages();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(ErrorFormatter.message(error))));
    }
  }

  Future<void> _pickGeneralFileForMessage() async {
    if (_isSending || !_chat.isAccepted) return;
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      withData: true,
    );
    final files = result?.files;
    if (files == null || files.isEmpty) return;
    final picked = files.first;
    if (picked.bytes == null || picked.name.trim().isEmpty) return;
    if (!mounted) return;
    setState(
      () => _pendingAttachment = _PendingAttachment(
        bytes: picked.bytes!,
        fileName: picked.name,
        mimeType: picked.extension != null
            ? 'application/${picked.extension}'
            : null,
        kind: _PendingAttachmentKind.file,
      ),
    );
  }

  void _openFileAndLocationMenu() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(
                Icons.insert_drive_file_outlined,
                color: AppColors.primary,
              ),
              title: const Text(
                'Partager un fichier',
                style: AppTextStyles.style(fontWeight: FontWeight.w600),
              ),
              onTap: () {
                Navigator.pop(context);
                _pickGeneralFileForMessage();
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.location_on_outlined,
                color: AppColors.primary,
              ),
              title: const Text(
                'Partager ma localisation',
                style: AppTextStyles.style(fontWeight: FontWeight.w600),
              ),
              onTap: () {
                Navigator.pop(context);
                _sendCurrentLocation();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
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

  // ignore: unused_element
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
      final property = await _fetchPropertyByIdUseCase(_chat.logementId);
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

  List<ChatMessageItem> _normalizeConversationMessages(
    ChatConversationSummary conversation,
    List<ChatMessageItem> source,
  ) {
    if (source.isNotEmpty) {
      final byId = <int, ChatMessageItem>{};
      for (final item in source) {
        byId[item.id] = item;
      }
      return byId.values.toList();
    }

    final requestMessage = (conversation.contactRequestMessage ?? '').trim();
    if (requestMessage.isEmpty) {
      return source;
    }

    final requestedBy = conversation.requestedByUserId;
    final isMine = requestedBy != null && requestedBy == _currentUserId;
    return [
      ChatMessageItem(
        id: -conversation.id,
        isMine: isMine,
        timeLabel: 'Maintenant',
        text: requestMessage,
      ),
    ];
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
      await _deleteMessageUseCase(conversationId: _chat.id, messageId: item.id);
      if (!mounted) return;
      setState(
        () => _messages = _messages.where((m) => m.id != item.id).toList(),
      );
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
                            showOnlineDot: _chat.isReallyOnline,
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
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    _OnlineStatusDot(
                                      isOnline: _chat.isReallyOnline,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        _otherPresenceLabel,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.style(
                                          fontSize: 11.2,
                                          color: _chat.isReallyOnline
                                              ? const Color(0xFF16A34A)
                                              : AppColors.grey.shade600,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (_otherIsTyping) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    'Tape en ce moment…',
                                    style: AppTextStyles.style(
                                      fontSize: 11,
                                      color: AppColors.primary.withValues(
                                        alpha: 0.9,
                                      ),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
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
        final isLastOutgoing = _isLastOutgoingMessage(index);
        final text = (item.text ?? '').trim();
        final isLocationOnly = _extractLocationUrl(item) != null;
        final isAttachmentOnly = item.hasAttachment && text.isEmpty;
        final isMediaOnly = isAttachmentOnly || isLocationOnly;

        return Align(
          alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
          child: GestureDetector(
            onLongPress: isMe ? () => _deleteMessage(item) : null,
            child: Container(
              margin: const AppSpacingInsets.only(bottom: 12),
              padding: isMediaOnly
                  ? EdgeInsets.zero
                  : const AppSpacingInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.76,
              ),
              decoration: BoxDecoration(
                color: isMediaOnly
                    ? AppColors.transparent
                    : isMe
                    ? AppColors.primary
                    : AppColors.white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(isMe ? 18 : 6),
                  bottomRight: Radius.circular(isMe ? 6 : 18),
                ),
                boxShadow: isMediaOnly
                    ? const []
                    : [
                        AppShadows.custom(
                          color: AppColors.black.withValues(alpha: 0.04),
                          blurRadius: 12,
                          offset: const Offset(0, 5),
                        ),
                      ],
              ),
              child: item.hasAttachment
                  ? _buildFileBubble(item, isMe, isLastOutgoing: isLastOutgoing)
                  : _buildTextBubble(
                      item,
                      isMe,
                      isLastOutgoing: isLastOutgoing,
                    ),
            ),
          ),
        );
      },
    );
  }

  bool _isLastOutgoingMessage(int index) {
    if (index < 0 || index >= _messages.length) return false;
    if (!_messages[index].isMine) return false;
    for (var i = _messages.length - 1; i > index; i--) {
      if (_messages[i].isMine) return false;
    }
    return true;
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

  Widget _buildLocationCard(String url, bool isMine) {
    return Container(
      width: 240,
      padding: const AppSpacingInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const AppSpacingInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.hexFFF1F4FF,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.location_on_rounded,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Position en direct',
                      style: AppTextStyles.style(
                        color: AppColors.textDark,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'SmartStay Location',
                      style: AppTextStyles.style(
                        color: AppColors.textGrey,
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 36,
            child: ElevatedButton.icon(
              onPressed: () async {
                await _openLocation(url);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadius.circular(10),
                ),
                padding: EdgeInsets.zero,
              ),
              icon: const Icon(Icons.map_rounded, size: 16),
              label: const Text(
                'Ouvrir Google Maps',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextBubble(
    ChatMessageItem item,
    bool isMe, {
    required bool isLastOutgoing,
  }) {
    final locationUrl = _extractLocationUrl(item);
    if (locationUrl != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildLocationCard(locationUrl, isMe),
          const SizedBox(height: 6),
          _messageMetaRow(
            item,
            isMe,
            isLastOutgoing: isLastOutgoing,
            neutral: true,
          ),
        ],
      );
    }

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
        _messageMetaRow(item, isMe, isLastOutgoing: isLastOutgoing),
      ],
    );
  }

  Widget _messageMetaRow(
    ChatMessageItem item,
    bool isMe, {
    required bool isLastOutgoing,
    bool neutral = false,
  }) {
    final metaColor = neutral
        ? AppColors.grey.shade500
        : isMe
        ? AppColors.white.withValues(alpha: 0.78)
        : AppColors.grey.shade500;
    final seenColor = neutral
        ? AppColors.primary.withValues(alpha: 0.82)
        : const Color(0xFFBFE1FF);
    if (!isMe) {
      return Text(
        item.timeLabel,
        style: AppTextStyles.style(
          fontSize: 10.5,
          color: metaColor,
          fontWeight: FontWeight.w600,
        ),
      );
    }
    if (!isLastOutgoing) {
      return Text(
        item.timeLabel,
        style: AppTextStyles.style(
          fontSize: 10.5,
          color: metaColor,
          fontWeight: FontWeight.w600,
        ),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          item.timeLabel,
          style: AppTextStyles.style(
            fontSize: 10.5,
            color: metaColor,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (item.isRead) ...[
          const SizedBox(width: 6),
          Text(
            'Vu',
            style: AppTextStyles.style(
              fontSize: 10.3,
              color: seenColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFileBubble(
    ChatMessageItem item,
    bool isMe, {
    required bool isLastOutgoing,
  }) {
    final isImage = _isImageAttachment(item);
    final hasCaption = (item.text ?? '').trim().isNotEmpty;
    final isStandaloneMedia = !hasCaption;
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
          _buildAttachmentHeader(item, isMe, standalone: isStandaloneMedia),
        if (hasCaption) ...[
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
        _messageMetaRow(
          item,
          isMe,
          isLastOutgoing: isLastOutgoing,
          neutral: isStandaloneMedia,
        ),
      ],
    );
  }

  Widget _buildAttachmentHeader(
    ChatMessageItem item,
    bool isMe, {
    bool standalone = false,
  }) {
    final isImage = _isImageAttachment(item);
    final isAudio = _isAudioAttachment(item);
    final content = Row(
      children: [
        Container(
          height: 38,
          width: 38,
          decoration: BoxDecoration(
            color: standalone
                ? AppColors.hexFFF1F4FF
                : isMe
                ? AppColors.white.withValues(alpha: 0.18)
                : AppColors.hexFFF1F4FF,
            borderRadius: AppRadius.circular(12),
          ),
          child: Icon(
            isImage
                ? Icons.image_rounded
                : isAudio
                ? Icons.mic_rounded
                : Icons.picture_as_pdf_rounded,
            color: standalone || !isMe ? AppColors.primary : AppColors.white,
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
              color: standalone || !isMe ? AppColors.textDark : AppColors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );

    if (!standalone) return content;

    return Container(
      width: 240,
      padding: const AppSpacingInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: content,
    );
  }

  bool _isImageAttachment(ChatMessageItem item) {
    final name = item.attachmentName?.toLowerCase() ?? '';
    return name.endsWith('.png') ||
        name.endsWith('.jpg') ||
        name.endsWith('.jpeg') ||
        name.endsWith('.webp');
  }

  bool _isAudioAttachment(ChatMessageItem item) {
    if (item.messageType == 'audio') return true;
    final name = item.attachmentName?.toLowerCase() ?? '';
    return name.endsWith('.mp3') ||
        name.endsWith('.wav') ||
        name.endsWith('.m4a') ||
        name.endsWith('.ogg') ||
        name.endsWith('.aac');
  }

  String? _extractLocationUrl(ChatMessageItem item) {
    if (item.messageType == 'location' &&
        item.locationLat != null &&
        item.locationLng != null) {
      return 'https://maps.google.com/?q=${item.locationLat},${item.locationLng}';
    }
    final value = (item.text ?? '').trim();
    if (value.toLowerCase().contains('maps.google.com/?q=')) {
      final idx = value.indexOf('https://');
      if (idx != -1) {
        return value.substring(idx).trim();
      }
    }
    final valLower = value.toLowerCase();
    if (!valLower.startsWith('localisation partagée:') &&
        !valLower.startsWith('localisation partagee:')) {
      return null;
    }
    final url = value.split(':').skip(1).join(':').trim();
    return url.isEmpty ? null : url;
  }

  Future<void> _openLocation(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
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
        color: AppColors.white,
        boxShadow: [
          AppShadows.custom(
            color: AppColors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, -3),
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
                  _pendingAttachment!.kind == _PendingAttachmentKind.image
                      ? ClipRRect(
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
                        )
                      : Container(
                          height: 54,
                          width: 54,
                          decoration: BoxDecoration(
                            color: AppColors.hexFFF1F4FF,
                            borderRadius: AppRadius.circular(14),
                          ),
                          child: Icon(
                            _pendingAttachment!.kind ==
                                    _PendingAttachmentKind.audio
                                ? Icons.mic_rounded
                                : Icons.insert_drive_file_rounded,
                            color: AppColors.primary,
                          ),
                        ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _pendingAttachment!.kind ==
                                  _PendingAttachmentKind.image
                              ? 'Photo prête à envoyer'
                              : _pendingAttachment!.kind ==
                                    _PendingAttachmentKind.audio
                              ? 'Vocal prêt à envoyer'
                              : 'Fichier prêt à envoyer',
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
              _attachmentActionIcon(
                icon: Icons.add_rounded,
                onTap: _chat.isAccepted && !_isBlockedByOther
                    ? _openFileAndLocationMenu
                    : null,
              ),
              const SizedBox(width: 6),
              _attachmentActionIcon(
                icon: Icons.photo_camera_outlined,
                onTap: _chat.isAccepted && !_isBlockedByOther
                    ? _pickImageForMessage
                    : null,
              ),
              const SizedBox(width: 6),
              _attachmentActionIcon(
                icon: Icons.image_outlined,
                onTap: _chat.isAccepted && !_isBlockedByOther
                    ? _pickImageForMessage
                    : null,
              ),
              const SizedBox(width: 6),
              _attachmentActionIcon(
                icon: Icons.mic_none_rounded,
                onTap: _chat.isAccepted && !_isBlockedByOther
                    ? _pickAudioForMessage
                    : null,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 48,
                  padding: const AppSpacingInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: AppRadius.circular(24),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _messageController,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _sendMessage(),
                          enabled: _chat.isAccepted && !_isBlockedByOther,
                          style: const AppTextStyles.style(
                            color: AppColors.textDark,
                          ),
                          decoration: InputDecoration(
                            hintText: _isBlockedByOther
                                ? 'Conversation bloquee'
                                : _chat.isAccepted
                                ? _pendingAttachment == null
                                      ? 'Ecrire un message...'
                                      : 'Ajouter un texte...'
                                : 'En attente d’acceptation...',
                            border: InputBorder.none,
                            hintStyle: AppTextStyles.style(
                              color: AppColors.textGrey,
                            ),
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: null,
                        child: Icon(
                          Icons.emoji_emotions_outlined,
                          color: AppColors.textGrey,
                          size: 22,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _isSending || !_chat.isAccepted || _isBlockedByOther
                    ? null
                    : _sendMessage,
                child: Container(
                  height: 48,
                  width: 48,
                  decoration: BoxDecoration(
                    color: _isSending || !_chat.isAccepted || _isBlockedByOther
                        ? const Color(0xFF5A6070)
                        : AppColors.primary,
                    borderRadius: AppRadius.circular(24),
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

  Widget _attachmentActionIcon({
    required IconData icon,
    required VoidCallback? onTap,
  }) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 36,
        width: 36,
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: AppRadius.circular(12),
          border: Border.all(
            color: enabled ? AppColors.border : AppColors.hint,
          ),
        ),
        child: Icon(
          icon,
          size: 20,
          color: enabled ? AppColors.primary : AppColors.textGrey,
        ),
      ),
    );
  }
}

enum _PendingAttachmentKind { image, audio, file }

ChatConversationSummary _copyConversationWithPresence(
  ChatConversationSummary chat,
  PresenceSnapshot presence,
) {
  return ChatConversationSummary(
    id: chat.id,
    logementId: chat.logementId,
    displayName: chat.displayName,
    lastMessage: chat.lastMessage,
    lastMessageAt: chat.lastMessageAt,
    unreadCount: chat.unreadCount,
    roleLabel: chat.roleLabel,
    propertyTitle: chat.propertyTitle,
    propertyPrice: chat.propertyPrice,
    propertyLocation: chat.propertyLocation,
    contactStatus: chat.contactStatus,
    otherUserId: chat.otherUserId,
    avatarUrl: chat.avatarUrl,
    isOnline: presence.isOnline,
    lastSeenAt: presence.lastSeenAt ?? presence.lastActivityAt,
    hasAttachment: chat.hasAttachment,
    contactRequestMessage: chat.contactRequestMessage,
    contactResponseMessage: chat.contactResponseMessage,
    requestedByUserId: chat.requestedByUserId,
    studentProfileId: chat.studentProfileId,
    ownerProfileId: chat.ownerProfileId,
    studentUserId: chat.studentUserId,
    ownerUserId: chat.ownerUserId,
    isRoommateChat: chat.isRoommateChat,
    roommateChatId: chat.roommateChatId,
    isBlocked: chat.isBlocked,
    blockedByUserId: chat.blockedByUserId,
    blockedUserId: chat.blockedUserId,
  );
}

class _PresenceSnapshot {
  const _PresenceSnapshot({required this.isOnline, this.lastSeenAt});

  final bool isOnline;
  final DateTime? lastSeenAt;
}

class _PendingAttachment {
  const _PendingAttachment({
    required this.bytes,
    required this.fileName,
    required this.kind,
    this.mimeType,
  });

  final Uint8List bytes;
  final String fileName;
  final _PendingAttachmentKind kind;
  final String? mimeType;
}

class _OnlineStatusDot extends StatefulWidget {
  const _OnlineStatusDot({required this.isOnline});

  final bool isOnline;

  @override
  State<_OnlineStatusDot> createState() => _OnlineStatusDotState();
}

class _OnlineStatusDotState extends State<_OnlineStatusDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _scale = Tween<double>(
      begin: 0.92,
      end: 1.12,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
    if (widget.isOnline) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _OnlineStatusDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isOnline && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.isOnline && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: widget.isOnline ? _scale : const AlwaysStoppedAnimation(1),
      child: Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(
          color: widget.isOnline
              ? const Color(0xFF22C55E)
              : AppColors.grey.shade400,
          shape: BoxShape.circle,
        ),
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
    final hasUnread = chat.unreadCount > 0;
    final timeLabel = _formatConversationTime(chat.lastMessageAt);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const AppSpacingInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: AppRadius.circular(22),
          border: Border.all(color: AppColors.hexFFE5E7EB),
          boxShadow: [
            AppShadows.custom(
              color: AppColors.black.withValues(alpha: 0.035),
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Avatar(
              imageUrl: chat.avatarUrl,
              name: chat.displayName,
              size: 62,
              radius: 18,
              showOnlineDot: chat.isReallyOnline,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          chat.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const AppTextStyles.style(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.hexFF242424,
                          ),
                        ),
                      ),
                      if (timeLabel.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Text(
                          timeLabel,
                          style: AppTextStyles.style(
                            fontSize: 11.3,
                            color: AppColors.grey.shade500,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: chat.isReallyOnline
                              ? const Color(0xFF22C55E)
                              : AppColors.grey.shade400,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _presenceText(chat),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.style(
                            fontSize: 11.4,
                            color: chat.isReallyOnline
                                ? const Color(0xFF16A34A)
                                : AppColors.grey.shade600,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        padding: const AppSpacingInsets.symmetric(
                          horizontal: 9,
                          vertical: 3.5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.hexFFF1F4FF,
                          borderRadius: AppRadius.circular(999),
                        ),
                        child: Text(
                          chat.roleLabel,
                          style: const AppTextStyles.style(
                            fontSize: 10.5,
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
                            fontSize: 11.8,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textGrey,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const AppTextStyles.style(
                            fontSize: 13.2,
                            color: AppColors.textDark,
                            fontWeight: FontWeight.w500,
                            height: 1.35,
                          ),
                        ),
                      ),
                      if (chat.isPending) ...[
                        const SizedBox(width: 10),
                        Container(
                          padding: const AppSpacingInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.hexFFFFF3D6,
                            borderRadius: AppRadius.circular(999),
                          ),
                          child: const Text(
                            'Pending',
                            style: AppTextStyles.style(
                              color: AppColors.hexFFB36B00,
                              fontSize: 10.8,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ] else if (hasUnread) ...[
                        const SizedBox(width: 10),
                        Container(
                          constraints: const BoxConstraints(minWidth: 22),
                          padding: const AppSpacingInsets.symmetric(
                            horizontal: 7,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: AppRadius.circular(999),
                          ),
                          child: Text(
                            '${chat.unreadCount}',
                            textAlign: TextAlign.center,
                            style: const AppTextStyles.style(
                              color: AppColors.white,
                              fontSize: 10.8,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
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

  String _presenceText(ChatConversationSummary chat) {
    if (chat.isReallyOnline) return 'En ligne';
    final seenAt = chat.lastSeenAt;
    if (seenAt == null) return 'Hors ligne';
    final diff = DateTime.now().toUtc().difference(seenAt.toUtc()).abs();
    if (diff.inMinutes < 1) return 'En ligne à l’instant';
    if (diff.inMinutes < 60) return 'En ligne il y a ${diff.inMinutes} min';
    if (diff.inHours < 24) {
      final hours = diff.inHours;
      final mins = diff.inMinutes % 60;
      return mins == 0
          ? 'En ligne il y a ${hours}h'
          : 'En ligne il y a ${hours}h $mins min';
    }
    final days = diff.inDays;
    final remainingHours = diff.inHours % 24;
    return remainingHours == 0
        ? 'En ligne il y a ${days}j'
        : 'En ligne il y a ${days}j ${remainingHours}h';
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({
    required this.imageUrl,
    required this.name,
    required this.size,
    required this.radius,
    this.showOnlineDot = false,
  });

  final String? imageUrl;
  final String name;
  final double size;
  final double radius;
  final bool showOnlineDot;

  String _getInitials(String value) {
    final parts = value.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return value.isNotEmpty ? value.substring(0, 1).toUpperCase() : 'S';
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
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
                    errorBuilder: (context, error, stackTrace) => Center(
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
        ),
        if (showOnlineDot)
          Positioned(
            right: -1,
            bottom: -1,
            child: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: const Color(0xFF22C55E),
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.white, width: 2),
              ),
            ),
          ),
      ],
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
