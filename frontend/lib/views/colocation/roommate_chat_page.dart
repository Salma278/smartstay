import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/utils/auth_flow.dart';
import 'package:smartstay/core/utils/error_formatter.dart';
import 'package:smartstay/model/colocation/domain/entities/colocation_models.dart';
import 'package:smartstay/views/chat/public_profile_page.dart';

class RoommateChatPage extends StatefulWidget {
  const RoommateChatPage({
    super.key,
    required this.chatId,
    required this.title,
    this.peerUserId,
    this.peerName,
    this.peerAvatarUrl,
  });

  final int chatId;
  final String title;
  final int? peerUserId;
  final String? peerName;
  final String? peerAvatarUrl;

  @override
  State<RoommateChatPage> createState() => _RoommateChatPageState();
}

class _RoommateChatPageState extends State<RoommateChatPage> {
  final TextEditingController _messageCtrl = TextEditingController();
  final _getSavedSessionUseCase =
      InjectionContainer.I.auth.getSavedSessionUseCase;
  final _fetchMessagesUseCase =
      InjectionContainer.I.colocation.fetchRoommateChatMessagesUseCase;
  final _sendMessageUseCase =
      InjectionContainer.I.colocation.sendRoommateMessageUseCase;
  final _fetchChatsUseCase = InjectionContainer.I.colocation.fetchRoommateChatsUseCase;
  final _markRoommateMessagesReadUseCase =
      InjectionContainer.I.colocation.markRoommateMessagesReadUseCase;
  final _acceptRoommateChatRequestUseCase =
      InjectionContainer.I.colocation.acceptRoommateChatRequestUseCase;
  final _rejectRoommateChatRequestUseCase =
      InjectionContainer.I.colocation.rejectRoommateChatRequestUseCase;
  final _deleteRoommateChatMessageUseCase =
      InjectionContainer.I.colocation.deleteRoommateChatMessageUseCase;
  final _blockRoommateChatUseCase =
      InjectionContainer.I.colocation.blockRoommateChatUseCase;
  final _unblockRoommateChatUseCase =
      InjectionContainer.I.colocation.unblockRoommateChatUseCase;
  final _fetchPublicProfileByUserIdUseCase =
      InjectionContainer.I.chat.fetchPublicProfileByUserIdUseCase;

  bool _loading = true;
  bool _sending = false;
  String? _error;
  List<RoommateMessage> _messages = const [];
  String _contactStatus = 'accepted';
  int? _requestedByUserId;
  int? _currentUserId;
  bool _isBlocked = false;
  int? _blockedByUserId;
  int? _blockedUserId;
  String? _resolvedPeerAvatarUrl;
  String? _resolvedPeerName;
  Timer? _refreshTimer;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
  _realtimeNotificationSub;

  @override
  void initState() {
    super.initState();
    _load();
    _hydratePeerProfile();
    _attachRealtimeListener();
    _startPolling();
  }

  Future<void> _hydratePeerProfile() async {
    final userId = widget.peerUserId;
    if (userId == null || userId <= 0) return;
    try {
      final profile = await _fetchPublicProfileByUserIdUseCase(
        userId,
        profileType: 'student',
      );
      if (!mounted) return;
      setState(() {
        _resolvedPeerAvatarUrl = profile.avatarUrl;
        _resolvedPeerName = profile.displayName.trim().isEmpty
            ? null
            : profile.displayName.trim();
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _realtimeNotificationSub?.cancel();
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final session = await _getSavedSessionUseCase();
      final chats = await _fetchChatsUseCase();
      RoommateChatPreview? currentChat;
      for (final chat in chats) {
        if (chat.id == widget.chatId) {
          currentChat = chat;
          break;
        }
      }
      final messages = await _fetchMessagesUseCase(widget.chatId);
      await _markRoommateMessagesReadUseCase(widget.chatId);
      if (!mounted) return;
      setState(() {
        _messages = messages;
        _currentUserId = session?.userId;
        _contactStatus = currentChat?.contactStatus ?? _contactStatus;
        _requestedByUserId = currentChat?.requestedByUserId;
        _isBlocked = currentChat?.isBlocked ?? false;
        _blockedByUserId = currentChat?.blockedByUserId;
        _blockedUserId = currentChat?.blockedUserId;
      });
    } catch (error) {
      if (AuthFlow.isSessionExpiredError(error)) {
        if (!mounted) return;
        await AuthFlow.logoutAndRedirectToLogin(
          context,
          message: 'Session expirée. Reconnecte-toi pour continuer.',
        );
        return;
      }
      if (!mounted) return;
      setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted && !silent) setState(() => _loading = false);
    }
  }

  Future<void> _openPublicProfile() async {
    final peerUserId = widget.peerUserId;
    if (peerUserId == null || peerUserId <= 0) return;
    final reviewedUserId = peerUserId;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PublicProfilePage(
          userId: peerUserId,
          conversationId: 0,
          reviewedUserId: reviewedUserId,
          profileType: 'student',
        ),
      ),
    );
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
          .listen((_) {
            if (!mounted) return;
            _load(silent: true);
          });
    } catch (_) {}
  }

  void _startPolling() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || _loading || _sending) return;
      _load(silent: true);
    });
  }

  Future<void> _send() async {
    final text = _messageCtrl.text.trim();
    if (text.isEmpty || _sending || !_isAccepted || _isBlockedByOther) return;
    setState(() => _sending = true);
    try {
      final message = await _sendMessageUseCase(widget.chatId, text);
      if (!mounted) return;
      _messageCtrl.clear();
      setState(() => _messages = [..._messages, message]);
    } catch (error) {
      if (AuthFlow.isSessionExpiredError(error)) {
        if (!mounted) return;
        await AuthFlow.logoutAndRedirectToLogin(
          context,
          message: 'Session expirée. Reconnecte-toi pour continuer.',
        );
        return;
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  bool get _isPending => _contactStatus == 'pending';
  bool get _isAccepted => _contactStatus == 'accepted';
  bool get _isBlockedByMe =>
      _isBlocked && _currentUserId != null && _blockedByUserId == _currentUserId;
  bool get _isBlockedByOther =>
      _isBlocked && _currentUserId != null && _blockedUserId == _currentUserId;
  bool get _canRespondPending =>
      _isPending && _currentUserId != null && _requestedByUserId != _currentUserId;

  Future<void> _toggleBlock() async {
    try {
      if (_isBlockedByMe) {
        await _unblockRoommateChatUseCase(widget.chatId);
      } else {
        await _blockRoommateChatUseCase(widget.chatId);
      }
      await _load(silent: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isBlockedByMe ? 'Utilisateur debloque' : 'Utilisateur bloque'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _deleteMessage(RoommateMessage message) async {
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
      await _deleteRoommateChatMessageUseCase(widget.chatId, message.id);
      if (!mounted) return;
      setState(() => _messages = _messages.where((m) => m.id != message.id).toList());
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Message supprime')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _acceptRequest() async {
    try {
      await _acceptRoommateChatRequestUseCase(widget.chatId);
      if (!mounted) return;
      setState(() => _contactStatus = 'accepted');
      await _load(silent: true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _rejectRequest() async {
    try {
      await _rejectRoommateChatRequestUseCase(widget.chatId);
      if (!mounted) return;
      setState(() => _contactStatus = 'rejected');
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = (_resolvedPeerName ?? widget.title).trim().isEmpty
        ? 'Étudiant'
        : (_resolvedPeerName ?? widget.title);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        titleSpacing: 0,
        title: InkWell(
          onTap: _openPublicProfile,
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.hexFFE8EEFF,
                backgroundImage:
                    (_resolvedAvatarUrl(_resolvedPeerAvatarUrl ?? widget.peerAvatarUrl) ?? '')
                            .trim()
                            .isNotEmpty
                    ? NetworkImage(
                        _resolvedAvatarUrl(_resolvedPeerAvatarUrl ?? widget.peerAvatarUrl)!,
                      )
                    : null,
                child:
                    (_resolvedAvatarUrl(_resolvedPeerAvatarUrl ?? widget.peerAvatarUrl) ?? '')
                            .trim()
                            .isEmpty
                    ? Text(
                        title.isNotEmpty
                            ? title.substring(0, 1).toUpperCase()
                            : 'E',
                        style: const AppTextStyles.style(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'toggle_block') {
                _toggleBlock();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                value: 'toggle_block',
                child: Text(_isBlockedByMe ? 'Debloquer' : 'Bloquer'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          if (_isPending)
            Container(
              width: double.infinity,
              margin: const AppSpacingInsets.fromLTRB(12, 10, 12, 0),
              padding: const AppSpacingInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.hexFFFFF3D6,
                borderRadius: AppRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _canRespondPending
                        ? 'Demande de contact reçue'
                        : 'Demande de contact envoyée',
                    style: const AppTextStyles.style(
                      fontWeight: FontWeight.w700,
                      color: AppColors.hexFFB36B00,
                    ),
                  ),
                  if (_canRespondPending) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _rejectRequest,
                            child: const Text('Refuser'),
                          ),
                        ),
                        const SizedBox(width: 8),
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
          if (_isBlockedByOther || _isBlockedByMe)
            Container(
              width: double.infinity,
              margin: const AppSpacingInsets.fromLTRB(12, 10, 12, 0),
              padding: const AppSpacingInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.hexFFFFF3D6,
                borderRadius: AppRadius.circular(12),
              ),
              child: Text(
                _isBlockedByOther
                    ? 'Vous etes bloque dans cette conversation.'
                    : 'Vous avez bloque cet utilisateur.',
                style: const AppTextStyles.style(
                  fontWeight: FontWeight.w700,
                  color: AppColors.hexFFB36B00,
                ),
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(child: Text(ErrorFormatter.message(_error!)))
                : ListView.builder(
                    padding: const AppSpacingInsets.all(16),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final message = _messages[index];
                      return Align(
                        alignment: message.isMine
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: GestureDetector(
                          onLongPress: message.isMine
                              ? () => _deleteMessage(message)
                              : null,
                          child: Container(
                            margin: const AppSpacingInsets.only(bottom: 8),
                            padding: const AppSpacingInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: message.isMine
                                  ? AppColors.hexFF2563EB
                                  : AppColors.white,
                              borderRadius: AppRadius.circular(18),
                              border: Border.all(
                                color: message.isMine
                                    ? AppColors.hexFF2563EB
                                    : AppColors.border,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  message.text,
                                  style: AppTextStyles.style(
                                    color: message.isMine
                                        ? AppColors.white
                                        : AppColors.textDark,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _formatTime(message.createdAt),
                                  style: AppTextStyles.style(
                                    color: message.isMine
                                        ? AppColors.white.withValues(alpha: 0.85)
                                        : AppColors.textGrey,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const AppSpacingInsets.fromLTRB(12, 8, 12, 10),
              decoration: const BoxDecoration(color: AppColors.background),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const AppSpacingInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: AppRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: TextField(
                        controller: _messageCtrl,
                        enabled: _isAccepted && !_isBlockedByOther,
                        decoration: InputDecoration(
                          hintText: _isBlockedByOther
                              ? 'Conversation bloquee'
                              : _isAccepted
                              ? 'Écrire un message...'
                              : 'Le chat sera ouvert après acceptation',
                          border: InputBorder.none,
                        ),
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: _sending || !_isAccepted || _isBlockedByOther
                        ? null
                        : _send,
                    child: Container(
                      height: 48,
                      width: 48,
                      decoration: BoxDecoration(
                        color: _sending || !_isAccepted || _isBlockedByOther
                            ? AppColors.hint
                            : AppColors.primary,
                        borderRadius: AppRadius.circular(16),
                      ),
                      child: _sending
                          ? const Padding(
                              padding: AppSpacingInsets.all(12),
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.white,
                              ),
                            )
                          : const Icon(
                              Icons.send_rounded,
                              color: AppColors.white,
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime? value) {
    if (value == null) return '';
    final local = value.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  String? _resolvedAvatarUrl(String? raw) {
    final value = raw?.trim();
    if (value == null || value.isEmpty) return null;
    if (value.startsWith('http://') || value.startsWith('https://')) {
      return value;
    }
    return '${AppSetting.baseUrl}${value.startsWith('/') ? '' : '/'}$value';
  }
}
