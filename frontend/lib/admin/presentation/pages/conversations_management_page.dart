/*
 *  Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Ecran admin: gere les interactions utilisateur et affiche les donnees metier.
import 'package:flutter/material.dart';
import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';
import 'package:smartstay/admin/domain/usecases/can_manage_conversations_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_admin_access_profile_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_conversations_usecase.dart';
import 'package:smartstay/admin/presentation/utils/admin_feedback.dart';
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/constants/app_color.dart';

// Widget page: point d'entree de cet ecran admin.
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

// Etat interne de la page: stocke filtres, donnees chargees et etats UI.
class _ConversationsManagementPageState
    extends State<ConversationsManagementPage> {
  List<Map<String, dynamic>> _conversations = [];
  AdminAccessProfile? _accessProfile;
  int? _hoveredConversationId;
  int _currentPage = 0;
  bool _isLoading = false;
  String? _errorMessage;
  int _totalConversations = 0;

  // Execute cette etape metier puis retourne le resultat attendu.
  int _parseId(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Map<String, dynamic> _asMap(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    return const {};
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  String _extractUserName(dynamic raw, String fallback) {
    final map = _asMap(raw);
    final nestedUser = _asMap(map['user']);
    final username =
        nestedUser['username']?.toString().trim() ??
        map['username']?.toString().trim() ??
        '';
    return username.isEmpty ? fallback : username;
  }

  bool _isAgentIAConversation(Map<String, dynamic> conv) {
    final type = conv['conversationType']?.toString().toLowerCase() ?? '';
    final source = conv['source']?.toString().toLowerCase() ?? '';
    return type == 'agent_ia' || source == 'agent_ia';
  }

  bool _isRoommateConversation(Map<String, dynamic> conv) {
    final type = conv['conversationType']?.toString().toLowerCase() ?? '';
    final source = conv['source']?.toString().toLowerCase() ?? '';
    return type == 'roommate' || source == 'roommate';
  }

  String _conversationTypeLabel(Map<String, dynamic> conv) {
    if (_isRoommateConversation(conv)) return 'Etudiant ↔ Etudiant';
    return _isAgentIAConversation(conv) ? 'Agent IA' : 'Chat utilisateurs';
  }

  IconData _conversationIcon(Map<String, dynamic> conv) {
    if (_isRoommateConversation(conv)) return Icons.groups_rounded;
    return _isAgentIAConversation(conv)
        ? Icons.smart_toy_rounded
        : Icons.forum_rounded;
  }

  ({String first, String second, String firstLabel, String secondLabel})
  _conversationParticipants(Map<String, dynamic> conv) {
    final student = _asMap(conv['student']);
    final owner = _asMap(conv['owner']);
    final isAgentIA = _isAgentIAConversation(conv);
    final isRoommate = _isRoommateConversation(conv);
    if (isRoommate) {
      final users = conv['users'] as List<dynamic>? ?? conv['participants'] as List<dynamic>? ?? const [];
      final first = users.isNotEmpty ? _asMap(users.first) : student;
      final second = users.length > 1 ? _asMap(users[1]) : owner;
      return (
        first: _extractUserName(first, 'Etudiant 1'),
        second: _extractUserName(second, 'Etudiant 2'),
        firstLabel: 'Etudiant',
        secondLabel: 'Etudiant',
      );
    }
    final firstName = _extractUserName(student, isAgentIA ? 'Agent IA' : 'Etudiant');
    final secondName = _extractUserName(owner, isAgentIA ? 'Agent IA' : 'Proprietaire');

    if (!isAgentIA) {
      return (
        first: firstName,
        second: secondName,
        firstLabel: 'Etudiant',
        secondLabel: 'Proprietaire',
      );
    }

    final firstIsAgent =
        student['isAgentIA'] == true ||
        (student['user_role']?.toString().toLowerCase() == 'agent_ia');
    final secondIsAgent =
        owner['isAgentIA'] == true ||
        (owner['user_role']?.toString().toLowerCase() == 'agent_ia');
    return (
      first: firstName,
      second: secondName,
      firstLabel: firstIsAgent ? 'Agent IA' : 'Utilisateur',
      secondLabel: secondIsAgent ? 'Agent IA' : 'Utilisateur',
    );
  }

  String _conversationTitle(Map<String, dynamic> conv) {
    final participants = _conversationParticipants(conv);
    return '${participants.first} ↔ ${participants.second}';
  }

  String _conversationSubject(Map<String, dynamic> conv) {
    if (_isAgentIAConversation(conv)) {
      final sessionId = conv['sessionId']?.toString().trim() ?? '';
      return sessionId.isEmpty
          ? 'Assistant SmartStay'
          : 'Assistant SmartStay • session $sessionId';
    }
    return (_asMap(conv['logement'])['title'] ?? 'Logement').toString();
  }

  String? _resolveMediaUrl(dynamic value) {
    final raw = value?.toString().trim();
    if (raw == null || raw.isEmpty) return null;
    if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
    return '${AppSetting.baseUrl}${raw.startsWith('/') ? '' : '/'}$raw';
  }

  String _messageTypeLabel(Map<String, dynamic> message) {
    final type = message['messageType']?.toString().trim().toLowerCase() ?? '';
    final attachment = _asMap(message['attachment']);
    final mime = attachment['mime']?.toString().toLowerCase() ?? '';
    if (type == 'image' || mime.startsWith('image/')) return 'Image';
    if (type == 'audio' || mime.startsWith('audio/')) return 'Audio';
    if (type == 'file' || attachment.isNotEmpty) return 'Fichier';
    if (type == 'location') return 'Localisation';
    return 'Message';
  }

  String _messagePreview(Map<String, dynamic> message) {
    final direct = message['preview']?.toString().trim() ?? '';
    if (direct.isNotEmpty) return direct;

    final text = message['text']?.toString().trim() ?? '';
    final label = _messageTypeLabel(message);
    final attachment = _asMap(message['attachment']);
    final attachmentName = attachment['name']?.toString().trim() ?? '';

    if (label == 'Message') return text.isEmpty ? 'Message' : text;
    if (label == 'Localisation') {
      return text.isEmpty
          ? (message['locationLabel']?.toString().trim().isNotEmpty == true
                ? message['locationLabel'].toString()
                : 'Localisation partagée')
          : text;
    }
    if (text.isNotEmpty) return '$label: $text';
    if (attachmentName.isNotEmpty) return '$label: $attachmentName';
    return label;
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  String _extractLastMessagePreview(Map<String, dynamic> conv) {
    final directPreview = conv['lastMessagePreview']?.toString().trim() ?? '';
    if (directPreview.isNotEmpty) return directPreview;

    final lastMessageRaw = conv['lastMessage'];
    final lastMessage = _asMap(lastMessageRaw);
    if (lastMessage.isNotEmpty) {
      return _messagePreview(lastMessage);
    }

    if (lastMessageRaw is String) {
      final text = lastMessageRaw.trim();
      if (text.isNotEmpty) return text;
    }

    final messages = conv['messages'] as List<dynamic>? ?? const [];
    if (messages.isNotEmpty) {
      final latest = _asMap(messages.last);
      if (latest.isNotEmpty) return _messagePreview(latest);
    }

    return 'Aucun message recent';
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  int _extractUnreadCount(Map<String, dynamic> conv) {
    final direct = _parseId(conv['unreadCount']);
    if (direct > 0) return direct;
    final snake = _parseId(conv['unread_count']);
    if (snake > 0) return snake;
    return _parseId(conv['unreadMessages']);
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  DateTime? _extractLastActivityDate(Map<String, dynamic> conv) {
    final directDate = conv['lastMessageAt'];
    if (directDate != null) return DateTime.tryParse(directDate.toString());

    final lastMessage = _asMap(conv['lastMessage']);
    final lastMessageDateRaw =
        lastMessage['createdAt'] ??
        lastMessage['updatedAt'] ??
        conv['updatedAt'] ??
        conv['createdAt'];
    if (lastMessageDateRaw == null) return null;
    return DateTime.tryParse(lastMessageDateRaw.toString());
  }

  // Execute cette etape metier puis retourne le resultat attendu.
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

  String _formatDateTime(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return '-';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month/$year $hour:$minute';
  }

  IconData _messageIcon(Map<String, dynamic> message) {
    return switch (_messageTypeLabel(message)) {
      'Image' => Icons.image_rounded,
      'Audio' => Icons.mic_rounded,
      'Fichier' => Icons.insert_drive_file_rounded,
      'Localisation' => Icons.location_on_rounded,
      _ => Icons.chat_bubble_outline_rounded,
    };
  }

  bool _isImageMessage(Map<String, dynamic> message) {
    if (_messageTypeLabel(message) == 'Image') return true;
    final attachment = _asMap(message['attachment']);
    final name = attachment['name']?.toString().toLowerCase() ?? '';
    return name.endsWith('.png') ||
        name.endsWith('.jpg') ||
        name.endsWith('.jpeg') ||
        name.endsWith('.webp');
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const AppSpacingInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 105,
            child: Text(
              label,
              style: const AppTextStyles.style(
                color: AppColors.hexFF64748B,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: const AppTextStyles.style(
                color: AppColors.hexFF1E293B,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _messageDetailTile(Map<String, dynamic> message) {
    final senderName = _extractUserName(message['sender'], 'Utilisateur');
    final label = _messageTypeLabel(message);
    final text = message['text']?.toString().trim() ?? '';
    final attachment = _asMap(message['attachment']);
    final attachmentName = attachment['name']?.toString().trim() ?? '';
    final attachmentUrl = _resolveMediaUrl(attachment['url']);
    final hasAttachment = attachment.isNotEmpty;
    final isImage = _isImageMessage(message) && attachmentUrl != null;
    final locationLat = message['locationLat']?.toString();
    final locationLng = message['locationLng']?.toString();
    final locationLabel = message['locationLabel']?.toString().trim() ?? '';

    return Container(
      width: double.infinity,
      margin: const AppSpacingInsets.only(bottom: 10),
      padding: const AppSpacingInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.hexFFF8FAFC,
        borderRadius: AppRadius.circular(14),
        border: Border.all(color: AppColors.hexFFE5E7EB),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(_messageIcon(message), size: 18, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  senderName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const AppTextStyles.style(
                    color: AppColors.hexFF1E293B,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const AppSpacingInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.hexFFE8F0FF,
                  borderRadius: AppRadius.circular(999),
                ),
                child: Text(
                  label,
                  style: const AppTextStyles.style(
                    color: AppColors.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SelectableText(
            _messagePreview(message),
            style: const AppTextStyles.style(
              color: AppColors.hexFF334155,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (text.isNotEmpty && _messagePreview(message) != text) ...[
            const SizedBox(height: 6),
            SelectableText(
              text,
              style: const AppTextStyles.style(color: AppColors.hexFF475569),
            ),
          ],
          if (isImage) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: AppRadius.circular(12),
              child: Image.network(
                attachmentUrl,
                height: 160,
                width: 240,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const Text('Image indisponible'),
              ),
            ),
          ] else if (hasAttachment) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.attach_file_rounded,
                  color: AppColors.hexFF64748B,
                  size: 18,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(
                        attachmentName.isEmpty
                            ? 'piece_jointe'
                            : attachmentName,
                        style: const AppTextStyles.style(
                          color: AppColors.hexFF1E293B,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (attachmentUrl != null)
                        SelectableText(
                          attachmentUrl,
                          style: const AppTextStyles.style(
                            color: AppColors.primary,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ],
          if (label == 'Localisation') ...[
            const SizedBox(height: 8),
            SelectableText(
              [
                if (locationLabel.isNotEmpty) locationLabel,
                if ((locationLat ?? '').isNotEmpty &&
                    (locationLng ?? '').isNotEmpty)
                  'https://maps.google.com/?q=$locationLat,$locationLng',
              ].join('\n'),
              style: const AppTextStyles.style(color: AppColors.primary),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            _formatDateTime(message['createdAt']),
            style: const AppTextStyles.style(
              color: AppColors.hexFF64748B,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  String _initials(String first, String second) {
    final a = first.trim().isEmpty ? 'E' : first.trim()[0].toUpperCase();
    final b = second.trim().isEmpty ? 'P' : second.trim()[0].toUpperCase();
    return '$a$b';
  }

  // Demarre la page: charge le contexte initial (profil, droits, puis donnees).
  @override
  void initState() {
    super.initState();
    _initialize();
  }

  // Verifie les droits d'acces puis lance le premier chargement des donnees.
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

  // Recupere les donnees depuis le backend puis met a jour l'etat de l'interface.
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

  // Execute l'action metier puis adapte l'UI selon succes/erreur.
  void _showConversationDetails(Map<String, dynamic> conv) {
    final participants = _conversationParticipants(conv);
    final subject = _conversationSubject(conv);
    final createdAt = _formatDateTime(conv['createdAt']);
    final updatedAt = _formatDateTime(conv['updatedAt']);
    final messages = (conv['messages'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final messagesCount = _parseId(conv['messagesCount']);
    final loadedMessagesCount = _parseId(conv['loadedMessagesCount']);
    final countLabel = messagesCount > 0
        ? '$loadedMessagesCount/$messagesCount messages affichés'
        : '${messages.length} message(s) affiché(s)';

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Détails conversation'),
        content: SizedBox(
          width: 720,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.72,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _detailRow('ID', '${conv['id']}'),
                  _detailRow('Type', _conversationTypeLabel(conv)),
                  _detailRow(participants.firstLabel, participants.first),
                  _detailRow(participants.secondLabel, participants.second),
                  _detailRow(
                    _isAgentIAConversation(conv) ? 'Sujet' : 'Logement',
                    subject,
                  ),
                  _detailRow('Créée', createdAt),
                  _detailRow('Mise à jour', updatedAt),
                  _detailRow('Dernier', _extractLastMessagePreview(conv)),
                  const SizedBox(height: 8),
                  const Divider(),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        _conversationIcon(conv),
                        color: AppColors.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Messages reçus - $countLabel',
                          style: const AppTextStyles.style(
                            color: AppColors.hexFF1E293B,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (messages.isEmpty)
                    const Text(
                      'Aucun message reçu pour cette conversation.',
                      style: AppTextStyles.style(color: AppColors.hexFF64748B),
                    )
                  else
                    ...messages.map(_messageDetailTile),
                ],
              ),
            ),
          ),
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
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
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
                      final participants = _conversationParticipants(conv);
                      final conversationTitle = _conversationTitle(conv);
                      final subject = _conversationSubject(conv);
                      final typeLabel = _conversationTypeLabel(conv);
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
                                      child: (_isAgentIAConversation(conv) ||
                                              _isRoommateConversation(conv))
                                          ? Icon(
                                              _conversationIcon(conv),
                                              color: AppColors.primary,
                                            )
                                          : Text(
                                              _initials(
                                                participants.first,
                                                participants.second,
                                              ),
                                              style:
                                                  const AppTextStyles.style(
                                                    color: AppColors.primary,
                                                    fontWeight:
                                                        FontWeight.w800,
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
                                                  conversationTitle,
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
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 6,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              Container(
                                                padding:
                                                    const AppSpacingInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 4,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: _isAgentIAConversation(
                                                    conv,
                                                  )
                                                      ? AppColors.hexFFE8F0FF
                                                      : AppColors.hexFFF1F5F9,
                                                  borderRadius:
                                                      AppRadius.circular(999),
                                                ),
                                                child: Text(
                                                  typeLabel,
                                                  style:
                                                      const AppTextStyles.style(
                                                        color:
                                                            AppColors.primary,
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                      ),
                                                ),
                                              ),
                                              Text(
                                                subject,
                                                style:
                                                    const AppTextStyles.style(
                                                      color:
                                                          AppColors.hexFF475569,
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                              ),
                                            ],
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
