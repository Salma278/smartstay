import 'package:flutter/material.dart';
import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';
import 'package:smartstay/admin/domain/usecases/can_manage_conversations_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_admin_access_profile_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_conversations_usecase.dart';
import 'package:smartstay/admin/presentation/utils/admin_feedback.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/constants/app_color.dart';

class ConversationsManagementPage extends StatefulWidget {
  ConversationsManagementPage({
    super.key,
    GetConversationsUseCase? getConversationsUseCase,
    GetAdminAccessProfileUseCase? getAdminAccessProfileUseCase,
    CanManageConversationsUseCase? canManageConversationsUseCase,
  }) : _getConversationsUseCase =
           getConversationsUseCase ??
           InjectionContainer.I.admin.getConversationsUseCase,
       _getAdminAccessProfileUseCase =
           getAdminAccessProfileUseCase ??
           InjectionContainer.I.admin.getAdminAccessProfileUseCase,
       _canManageConversationsUseCase =
           canManageConversationsUseCase ??
           InjectionContainer.I.admin.canManageConversationsUseCase;

  final GetConversationsUseCase _getConversationsUseCase;
  final GetAdminAccessProfileUseCase _getAdminAccessProfileUseCase;
  final CanManageConversationsUseCase _canManageConversationsUseCase;

  @override
  State<ConversationsManagementPage> createState() =>
      _ConversationsManagementPageState();
}

class _ConversationsManagementPageState
    extends State<ConversationsManagementPage> {
  List<Map<String, dynamic>> _conversations = [];
  AdminAccessProfile? _accessProfile;
  int? _hoveredConversationId;
  int _currentPage = 0;
  bool _isLoading = false;
  String? _errorMessage;
  int _totalConversations = 0;

  int _parseId(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  Map<String, dynamic> _asMap(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    return const {};
  }

  String _extractUserName(dynamic raw, String fallback) {
    final map = _asMap(raw);
    final nestedUser = _asMap(map['user']);
    final username =
        nestedUser['username']?.toString().trim() ??
        map['username']?.toString().trim() ??
        '';
    return username.isEmpty ? fallback : username;
  }

  String _extractLastMessagePreview(Map<String, dynamic> conv) {
    final lastMessageRaw = conv['lastMessage'];
    if (lastMessageRaw is String) {
      final text = lastMessageRaw.trim();
      if (text.isNotEmpty) return text;
    }

    final lastMessage = _asMap(lastMessageRaw);
    if (lastMessage.isNotEmpty) {
      final fromLast =
          lastMessage['content']?.toString().trim() ??
          lastMessage['message']?.toString().trim() ??
          lastMessage['text']?.toString().trim() ??
          '';
      if (fromLast.isNotEmpty) return fromLast;
    }

    final messages = conv['messages'] as List<dynamic>? ?? const [];
    if (messages.isNotEmpty) {
      final latest = _asMap(messages.last);
      final fromList =
          latest['content']?.toString().trim() ??
          latest['message']?.toString().trim() ??
          latest['text']?.toString().trim() ??
          '';
      if (fromList.isNotEmpty) return fromList;
    }

    return 'Aucun message recent';
  }

  int _extractUnreadCount(Map<String, dynamic> conv) {
    final direct = _parseId(conv['unreadCount']);
    if (direct > 0) return direct;
    final snake = _parseId(conv['unread_count']);
    if (snake > 0) return snake;
    return _parseId(conv['unreadMessages']);
  }

  DateTime? _extractLastActivityDate(Map<String, dynamic> conv) {
    final lastMessage = _asMap(conv['lastMessage']);
    final lastMessageDateRaw =
        lastMessage['createdAt'] ??
        lastMessage['updatedAt'] ??
        conv['updatedAt'] ??
        conv['createdAt'];
    if (lastMessageDateRaw == null) return null;
    return DateTime.tryParse(lastMessageDateRaw.toString());
  }

  String _relativeTime(DateTime? date) {
    if (date == null) return '-';
    final now = DateTime.now();
    final diff = now.difference(date.toLocal());
    if (diff.inSeconds < 60) return 'A l instant';
    if (diff.inMinutes < 60) return 'Il y a ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'Il y a ${diff.inHours} h';
    if (diff.inDays < 7) return 'Il y a ${diff.inDays} j';
    final d = date.toLocal();
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
  }

  String _initials(String first, String second) {
    final a = first.trim().isEmpty ? 'E' : first.trim()[0].toUpperCase();
    final b = second.trim().isEmpty ? 'P' : second.trim()[0].toUpperCase();
    return '$a$b';
  }

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final profile = await widget._getAdminAccessProfileUseCase();
      if (!mounted) return;
      if (!widget._canManageConversationsUseCase(profile)) {
        setState(() {
          _accessProfile = profile;
          _errorMessage = 'Acces refuse a la gestion des conversations';
          _isLoading = false;
        });
        return;
      }
      setState(() => _accessProfile = profile);
      await _loadConversations();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _loadConversations() async {
    final profile = _accessProfile;
    if (profile != null && !widget._canManageConversationsUseCase(profile)) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Acces refuse a la gestion des conversations';
        _isLoading = false;
      });
      return;
    }
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final result = await widget._getConversationsUseCase(page: _currentPage);

      if (!mounted) return;
      final rows = (result['data'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      setState(() {
        _conversations = rows;
        _totalConversations = result['meta']?['pagination']?['total'] ?? 0;
        _errorMessage = null;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  void _showConversationDetails(Map<String, dynamic> conv) {
    final student = _asMap(conv['student']);
    final owner = _asMap(conv['owner']);
    final logement = _asMap(conv['logement']);
    final studentName =
        _asMap(student['user'])['username']?.toString() ?? 'Étudiant';
    final ownerName =
        _asMap(owner['user'])['username']?.toString() ?? 'Propriétaire';
    final logementTitle = logement['title']?.toString() ?? 'Logement';
    final createdAt = conv['createdAt']?.toString() ?? '-';
    final updatedAt = conv['updatedAt']?.toString() ?? '-';

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Détails conversation'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('ID: ${conv['id']}'),
            const SizedBox(height: 8),
            Text('Étudiant: $studentName'),
            const SizedBox(height: 8),
            Text('Propriétaire: $ownerName'),
            const SizedBox(height: 8),
            Text('Logement: $logementTitle'),
            const SizedBox(height: 8),
            Text('Créée: $createdAt'),
            const SizedBox(height: 8),
            Text('Mise à jour: $updatedAt'),
          ],
        ),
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
    final pageSize = 25;
    final maxPage = ((_totalConversations / pageSize).ceil()).clamp(1, 999999);

    return Scaffold(
      backgroundColor: AppColors.hexFFF5F7FB,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        elevation: 0,
        title: const Text('Gestion des conversations'),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _loadConversations,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          if (_errorMessage != null) buildAdminInlineError(_errorMessage!),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _conversations.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Icon(
                          Icons.forum_outlined,
                          size: 46,
                          color: AppColors.hexFF95A3BC,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'Aucune conversation',
                          style: AppTextStyles.style(
                            color: AppColors.hexFF64748B,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const AppSpacingInsets.fromLTRB(16, 12, 16, 18),
                    itemCount: _conversations.length,
                    itemBuilder: (ctx, idx) {
                      final conv = _conversations[idx];
                      final convId = _parseId(conv['id']);
                      final isHovered = _hoveredConversationId == convId;
                      final studentName = _extractUserName(
                        conv['student'],
                        'Etudiant',
                      );
                      final ownerName = _extractUserName(
                        conv['owner'],
                        'Proprietaire',
                      );
                      final logement =
                          (_asMap(conv['logement'])['title'] ?? 'Logement')
                              .toString();
                      final preview = _extractLastMessagePreview(conv);
                      final relativeTime = _relativeTime(
                        _extractLastActivityDate(conv),
                      );
                      final unreadCount = _extractUnreadCount(conv);

                      return Padding(
                        padding: const AppSpacingInsets.only(bottom: 10),
                        child: MouseRegion(
                          onEnter: (_) =>
                              setState(() => _hoveredConversationId = convId),
                          onExit: (_) =>
                              setState(() => _hoveredConversationId = null),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            curve: Curves.easeOut,
                            decoration: BoxDecoration(
                              color: isHovered
                                  ? AppColors.hexFFF8FAFE
                                  : AppColors.white,
                              borderRadius: AppRadius.circular(20),
                              border: Border.all(
                                color: isHovered
                                    ? AppColors.hexFFBFD0FF
                                    : AppColors.hexFFE7ECF3,
                              ),
                              boxShadow: [
                                AppShadows.custom(
                                  color: isHovered
                                      ? AppColors.primary.withValues(
                                          alpha: 0.10,
                                        )
                                      : AppColors.hex120F172A,
                                  blurRadius: isHovered ? 18 : 12,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: InkWell(
                              borderRadius: AppRadius.circular(20),
                              onTap: () => _showConversationDetails(conv),
                              child: Padding(
                                padding: const AppSpacingInsets.all(14),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CircleAvatar(
                                      radius: 24,
                                      backgroundColor: AppColors.hexFFEAF0FF,
                                      child: Text(
                                        _initials(studentName, ownerName),
                                        style: const AppTextStyles.style(
                                          color: AppColors.primary,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  '$studentName ↔ $ownerName',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style:
                                                      const AppTextStyles.style(
                                                        color: AppColors
                                                            .hexFF1E293B,
                                                        fontSize: 16,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                ),
                                              ),
                                              Text(
                                                relativeTime,
                                                style:
                                                    const AppTextStyles.style(
                                                      color:
                                                          AppColors.hexFF64748B,
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            logement,
                                            style: const AppTextStyles.style(
                                              color: AppColors.hexFF475569,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            preview,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const AppTextStyles.style(
                                              color: AppColors.hexFF64748B,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        if (unreadCount > 0)
                                          Container(
                                            padding:
                                                const AppSpacingInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 4,
                                                ),
                                            decoration: BoxDecoration(
                                              color: AppColors.primary,
                                              borderRadius: AppRadius.circular(
                                                999,
                                              ),
                                            ),
                                            child: Text(
                                              unreadCount > 99
                                                  ? '99+'
                                                  : '$unreadCount',
                                              style: const AppTextStyles.style(
                                                color: AppColors.white,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          )
                                        else
                                          const SizedBox(height: 22),
                                        PopupMenuButton<String>(
                                          onSelected: (value) {
                                            if (value == 'details') {
                                              _showConversationDetails(conv);
                                            }
                                          },
                                          itemBuilder: (ctx) => const [
                                            PopupMenuItem<String>(
                                              value: 'details',
                                              child: Text('Voir details'),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const AppSpacingInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: _currentPage > 0
                      ? () {
                          setState(() => _currentPage--);
                          _loadConversations();
                        }
                      : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                Text('${_currentPage + 1}/$maxPage'),
                IconButton(
                  onPressed: _currentPage < maxPage - 1
                      ? () {
                          setState(() => _currentPage++);
                          _loadConversations();
                        }
                      : null,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
