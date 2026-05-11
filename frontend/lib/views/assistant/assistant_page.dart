/*
 * TUN (Assistant Frontend):
 * - UI principale assistant: affichage chat, saisie user, et rendu réponses.
 * - Hédha commentaire mta3 compréhension rapide avant lecture détail code.
 */

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/services/assistant/assistant_api_service.dart';
import 'package:smartstay/views/assistant/assistant_engine.dart';
import 'package:smartstay/views/chat/public_profile_page.dart';
import 'package:smartstay/views/assistant/provider/assistant_provider.dart';
import 'package:smartstay/views/colocation/roommate_chat_page.dart';
import 'package:smartstay/views/home/property.dart';
import 'package:smartstay/views/home/property_details_page.dart';

class AssistantPage extends StatefulWidget {
  const AssistantPage({super.key, this.onPropertyOpened});

  final Future<void> Function(Property property)? onPropertyOpened;

  @override
  State<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends State<AssistantPage> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _inputFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  final _fetchRoommateChatsUseCase =
      InjectionContainer.I.colocation.fetchRoommateChatsUseCase;
  final _contactColocationPostUseCase =
      InjectionContainer.I.colocation.contactColocationPostUseCase;
  final _contactRoommateByUserIdUseCase =
      InjectionContainer.I.colocation.contactRoommateByUserIdUseCase;

  int _lastRenderedMessageCount = 0;

  @override
  void dispose() {
    _controller.dispose();
    _inputFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage([String? quickPrompt]) async {
    final provider = context.read<AssistantProvider>();
    final text = (quickPrompt ?? _controller.text).trim();
    if (text.isEmpty) return;

    await provider.sendMessage(text);
    if (!mounted) return;
    _controller.clear();
    provider.setVoiceTextResult('');
    _inputFocusNode.requestFocus();
  }

  Future<void> _openProperty(Property property) async {
    await widget.onPropertyOpened?.call(property);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DetailsPage(property: property)),
    );
  }

  Future<void> _onViewMatchProfile(AssistantApiMatch match) async {
    debugPrint('MATCH ACTION: view profile ${match.userId}');
    final property = _resolvePropertyForMatch(match);
    final targetUserId = match.userId > 0 ? match.userId : (property?.ownerId ?? -1);
    if (targetUserId > 0) {
      try {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => PublicProfilePage(
              userId: targetUserId,
              conversationId: 0,
              reviewedUserId: targetUserId,
              profileType: 'owner',
            ),
          ),
        );
        return;
      } catch (_) {}
    }
    if (property != null) {
      await _openProperty(property);
      return;
    }
    if (!mounted) return;
    final name = match.name.trim().isEmpty ? 'cet utilisateur' : match.name;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Profil indisponible pour $name')),
    );
  }

  Future<void> _onContactMatch(AssistantApiMatch match) async {
    debugPrint('MATCH ACTION: contact ${match.userId}');
    final property = _resolvePropertyForMatch(match);
    final targetUserId = match.userId > 0 ? match.userId : (property?.ownerId ?? -1);
    final postId = property?.colocationPostId;
    try {
      int chatId;
      if (postId != null && postId > 0) {
        chatId = await _contactColocationPostUseCase(postId);
      } else if (targetUserId > 0) {
        chatId = await _contactRoommateByUserIdUseCase(targetUserId);
      } else {
        throw Exception('Identifiant de contact introuvable.');
      }
      final chats = await _fetchRoommateChatsUseCase();
      final found = chats.where((chat) => chat.id == chatId).toList();
      final chat = found.isNotEmpty ? found.first : null;
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => RoommateChatPage(
            chatId: chatId,
            title: (chat?.peerName ?? match.name).trim().isEmpty
                ? 'Etudiant'
                : (chat?.peerName ?? match.name),
            peerUserId: chat?.peerId ?? targetUserId,
            peerName: chat?.peerName ?? match.name,
            peerAvatarUrl: chat?.peerAvatarUrl,
          ),
        ),
      );
      return;
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Impossible d’ouvrir la discussion pour cette annonce.'),
      ),
    );
  }

  Property? _resolvePropertyForMatch(AssistantApiMatch match) {
    final provider = context.read<AssistantProvider>();
    final scoped = provider.lastResults;
    final all = provider.properties;
    final results = <Property>[...scoped, ...all];
    final targetName = match.name.trim().toLowerCase();
    final targetCity = match.city.trim().toLowerCase();

    for (final p in results) {
      final sameName = p.nom.trim().toLowerCase() == targetName;
      final sameCity = p.lieu.trim().toLowerCase() == targetCity;
      final sameBudget = match.budget != null && p.prix == match.budget;
      if (sameName && (sameCity || sameBudget)) return p;
    }
    for (final p in results) {
      if (p.nom.trim().toLowerCase() == targetName) return p;
    }
    return null;
  }

  void _maybeAutoScroll(int messageCount) {
    if (messageCount <= _lastRenderedMessageCount) return;

    _lastRenderedMessageCount = messageCount;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 240,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final assistant = context.watch<AssistantProvider>();
    final messages = assistant.messages;
    _maybeAutoScroll(messages.length);
    if (assistant.voiceTextResult.isNotEmpty &&
        assistant.voiceTextResult != _controller.text &&
        !assistant.isSending) {
      _controller.value = TextEditingValue(
        text: assistant.voiceTextResult,
        selection: TextSelection.collapsed(
          offset: assistant.voiceTextResult.length,
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const AppSpacingInsets.fromLTRB(18, 14, 18, 14),
              child: Row(
                children: [
                  _IconShell(
                    icon: Icons.arrow_back_ios_new_rounded,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const Spacer(),
                  const Text(
                    'Assistant IA',
                    style: AppTextStyles.style(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textDark,
                    ),
                  ),
                  const Spacer(),
                  _IconShell(
                    icon: Icons.restart_alt_rounded,
                    onTap: assistant.isSending
                        ? () {}
                        : () => context.read<AssistantProvider>().clearChat(),
                  ),
                  if (kDebugMode) ...[
                    const SizedBox(width: 8),
                    _IconShell(
                      icon: assistant.assistantDebugMode
                          ? Icons.bug_report_rounded
                          : Icons.bug_report_outlined,
                      onTap: () => context
                          .read<AssistantProvider>()
                          .toggleAssistantDebugMode(),
                    ),
                  ],
                ],
              ),
            ),
            const Padding(
              padding: AppSpacingInsets.symmetric(horizontal: 18),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Recherche intelligente',
                      style: AppTextStyles.style(
                        fontSize: 31,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Je peux recommander des logements, expliquer mes choix et t\'aider a cibler ton budget, ta zone et le bon type de logement.',
                      style: AppTextStyles.style(
                        color: AppColors.textGrey,
                        height: 1.55,
                        fontSize: 14.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (assistant.assistantDebugMode)
              Padding(
                padding: const AppSpacingInsets.fromLTRB(18, 10, 18, 0),
                child: _AssistantDebugStatsCard(
                  stats: assistant.assistantDebugStats,
                  onCopyJson: () async {
                    await Clipboard.setData(
                      ClipboardData(text: assistant.assistantDebugStatsJson()),
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('JSON debug copié')),
                    );
                  },
                ),
              ),
            if (assistant.hasCancelOptions)
              Padding(
                padding: const AppSpacingInsets.fromLTRB(18, 12, 18, 0),
                child: _CancelOptionsCard(
                  options: assistant.cancelBookingOptions,
                  onTapOption: assistant.isSending
                      ? null
                      : (option) => context
                            .read<AssistantProvider>()
                            .requestCancelReservationOption(option),
                ),
              ),
            if (assistant.hasPendingCancellation)
              Padding(
                padding: const AppSpacingInsets.fromLTRB(18, 12, 18, 0),
                child: _CancellationConfirmationCard(
                  title: assistant.pendingCancelTitle,
                  onConfirm: assistant.isSending
                      ? null
                      : () => context
                            .read<AssistantProvider>()
                            .confirmCancellation(),
                  onCancel: assistant.isSending
                      ? null
                      : () => context
                            .read<AssistantProvider>()
                            .cancelPendingCancellation(),
                ),
              ),
            if (assistant.hasPendingBooking)
              Padding(
                padding: const AppSpacingInsets.fromLTRB(18, 12, 18, 0),
                child: _BookingConfirmationCard(
                  title: assistant.pendingBookingProperty?.nom,
                  onConfirm: assistant.isSending
                      ? null
                      : () =>
                            context.read<AssistantProvider>().confirmBooking(),
                  onCancel: assistant.isSending
                      ? null
                      : () => context
                            .read<AssistantProvider>()
                            .cancelPendingBooking(),
                ),
              ),
            if (assistant.hasPendingFeedbackAction)
              Padding(
                padding: const AppSpacingInsets.fromLTRB(18, 12, 18, 0),
                child: _FeedbackActionConfirmationCard(
                  title: assistant.pendingFeedbackActionLabel,
                  onConfirm: assistant.isSending
                      ? null
                      : () => context
                            .read<AssistantProvider>()
                            .confirmPendingFeedbackAction(),
                  onCancel: assistant.isSending
                      ? null
                      : () => context
                            .read<AssistantProvider>()
                            .cancelPendingFeedbackAction(),
                ),
              ),
            const SizedBox(height: 14),
            SizedBox(
              height: 40,
              child: ListView(
                padding: const AppSpacingInsets.symmetric(horizontal: 18),
                scrollDirection: Axis.horizontal,
                children: [
                  _QuickPromptChip(
                    label: 'Chercher logement a Jendouba',
                    onTap: () =>
                        _sendMessage('Je cherche un studio a Jendouba'),
                  ),
                  _QuickPromptChip(
                    label: 'Logement moins de 500 TND',
                    onTap: () => _sendMessage('Logement moins de 500 TND'),
                  ),
                  _QuickPromptChip(
                    label: 'Voir mes reservations',
                    onTap: () => _sendMessage('Montre mes reservations'),
                  ),
                  _QuickPromptChip(
                    label: 'Annuler reservation',
                    onTap: () => _sendMessage('Annule ma reservation'),
                  ),
                  _QuickPromptChip(
                    label: 'Recommander un logement',
                    onTap: () => _sendMessage('Recommande un logement'),
                  ),
                  _QuickPromptChip(
                    label: 'Budget 300',
                    onTap: () => _sendMessage('logement budget 300'),
                  ),
                  _QuickPromptChip(
                    label: 'Ville',
                    onTap: () => _sendMessage('logement fi jendouba'),
                  ),
                  _QuickPromptChip(
                    label: 'Type',
                    onTap: () => _sendMessage('studio'),
                  ),
                  _QuickPromptChip(
                    label: 'Wifi',
                    onTap: () => _sendMessage('logement avec wifi'),
                  ),
                  _QuickPromptChip(
                    label: 'Meublé',
                    onTap: () => _sendMessage('appartement meublé'),
                  ),
                  _QuickPromptChip(
                    label: 'Proche université',
                    onTap: () => _sendMessage('chambre proche université'),
                  ),
                  _QuickPromptChip(
                    label: 'Moins cher',
                    onTap: () => _sendMessage('logement moins cher'),
                  ),
                ],
              ),
            ),
            if (assistant.hasError)
              Padding(
                padding: const AppSpacingInsets.fromLTRB(18, 12, 18, 0),
                child: Container(
                  width: double.infinity,
                  padding: const AppSpacingInsets.fromLTRB(12, 10, 10, 10),
                  decoration: BoxDecoration(
                    color: AppColors.hexFFFFF1F2,
                    borderRadius: AppRadius.circular(14),
                    border: Border.all(color: AppColors.hexFFFEE2E2),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.warning_amber_rounded, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          assistant.errorMessage ?? 'Erreur inconnue.',
                          style: const AppTextStyles.style(
                            color: AppColors.textDark,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: assistant.isSending
                            ? null
                            : () => context
                                  .read<AssistantProvider>()
                                  .retryLastMessage(),
                        child: const Text('Reessayer'),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 14),
            Expanded(
              child: assistant.isPreparing
                  ? const Center(child: CircularProgressIndicator())
                  : messages.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: AppSpacingInsets.symmetric(horizontal: 22),
                        child: Text(
                          'Le chat est vide. Lance une premiere demande pour commencer.',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.style(
                            color: AppColors.textGrey,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    )
                  : ListView.separated(
                      controller: _scrollController,
                      padding: const AppSpacingInsets.fromLTRB(18, 0, 18, 18),
                      physics: const BouncingScrollPhysics(),
                      itemCount: messages.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 14),
                      itemBuilder: (context, index) {
                        final message = messages[index];
                        return _AssistantBubble(
                          message: message,
                          showDebug: assistant.assistantDebugMode,
                          onPropertyTap: _openProperty,
                          onQuickActionTap: _sendMessage,
                          onFeedback: (isHelpful) async {
                            String? reason;
                            if (!isHelpful) {
                              reason = await showModalBottomSheet<String>(
                                context: context,
                                builder: (context) => const _FeedbackReasonSheet(),
                              );
                              if (reason == null || reason.trim().isEmpty) return;
                            }
                            if (!context.mounted) return;
                            context.read<AssistantProvider>().setMessageFeedback(
                              timestamp: message.timestamp,
                              isHelpful: isHelpful,
                              reason: reason,
                            );
                          },
                          onBookingTap: (property) => context
                              .read<AssistantProvider>()
                              .requestBooking(property.logementId),
                          onViewMatchProfileTap: _onViewMatchProfile,
                          onContactMatchTap: _onContactMatch,
                        );
                      },
                    ),
            ),
            Container(
              padding: const AppSpacingInsets.fromLTRB(18, 12, 18, 18),
              decoration: const BoxDecoration(
                color: AppColors.white,
                border: Border(top: BorderSide(color: AppColors.surfaceBorder)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const AppSpacingInsets.symmetric(
                            horizontal: 14,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.hexFFF8FAFF,
                            borderRadius: AppRadius.circular(18),
                            border: Border.all(color: AppColors.surfaceBorder),
                          ),
                          child: TextField(
                            controller: _controller,
                            focusNode: _inputFocusNode,
                            enabled: !assistant.isSending,
                            onSubmitted: (_) => _sendMessage(),
                            decoration: const InputDecoration(
                              hintText: 'Pose ta question a l\'assistant IA...',
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        height: 52,
                        width: 52,
                        child: ElevatedButton(
                          onPressed: assistant.isSending
                              ? null
                              : () => context
                                    .read<AssistantProvider>()
                                    .toggleListening(),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: assistant.isListening
                                ? AppColors.hexFFDC2626
                                : AppColors.hexFFEAF0FF,
                            shape: RoundedRectangleBorder(
                              borderRadius: AppRadius.circular(18),
                            ),
                            elevation: 0,
                          ),
                          child: Icon(
                            assistant.isListening ? Icons.mic : Icons.mic_none,
                            color: assistant.isListening
                                ? AppColors.white
                                : AppColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        height: 52,
                        width: 52,
                        child: ElevatedButton(
                          onPressed: assistant.isSending ? null : _sendMessage,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            shape: RoundedRectangleBorder(
                              borderRadius: AppRadius.circular(18),
                            ),
                          ),
                          child: assistant.isSending
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      AppColors.white,
                                    ),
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
                  if (assistant.isSpeechInitialized) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          assistant.isListening
                              ? Icons.graphic_eq_rounded
                              : Icons.settings_voice_rounded,
                          size: 15,
                          color: assistant.isListening
                              ? AppColors.hexFFDC2626
                              : AppColors.textGrey,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            assistant.isListening
                                ? 'Ecoute en cours... parle maintenant'
                                : 'Etat vocal: ${assistant.speechStatus}',
                            style: const AppTextStyles.style(
                              fontSize: 12.5,
                              color: AppColors.textGrey,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (assistant.speechErrorMessage != null &&
                      assistant.speechErrorMessage!.trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          size: 15,
                          color: AppColors.hexFFDC2626,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            assistant.speechErrorMessage!,
                            style: const AppTextStyles.style(
                              fontSize: 12.5,
                              color: AppColors.hexFFDC2626,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AssistantBubble extends StatelessWidget {
  const _AssistantBubble({
    required this.message,
    required this.showDebug,
    required this.onPropertyTap,
    required this.onQuickActionTap,
    required this.onFeedback,
    required this.onBookingTap,
    required this.onViewMatchProfileTap,
    required this.onContactMatchTap,
  });

  final AssistantChatMessage message;
  final bool showDebug;
  final Future<void> Function(Property property) onPropertyTap;
  final Future<void> Function([String? quickPrompt]) onQuickActionTap;
  final void Function(bool isHelpful) onFeedback;
  final void Function(Property property) onBookingTap;
  final Future<void> Function(AssistantApiMatch match) onViewMatchProfileTap;
  final Future<void> Function(AssistantApiMatch match) onContactMatchTap;

  @override
  Widget build(BuildContext context) {
    final isAssistant = message.isAssistant;
    final quickActions = _buildDynamicQuickActions(message);

    return Align(
      alignment: isAssistant ? Alignment.centerLeft : Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        child: Column(
          crossAxisAlignment: isAssistant
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.end,
          children: [
            Container(
              padding: const AppSpacingInsets.all(16),
              decoration: BoxDecoration(
                color: isAssistant ? AppColors.hexFFF7F9FD : AppColors.primary,
                borderRadius: AppRadius.circular(22),
                border: isAssistant
                    ? Border.all(color: AppColors.surfaceBorder)
                    : null,
              ),
              child: Text(
                message.text,
                style: AppTextStyles.style(
                  color: isAssistant ? AppColors.textDark : AppColors.white,
                  fontSize: 14.5,
                  height: 1.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (isAssistant && message.intentBadge != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const AppSpacingInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.hexFFF1F4FF,
                  borderRadius: AppRadius.circular(999),
                ),
                child: Text(
                  message.intentBadge!,
                  style: const AppTextStyles.style(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
            if (isAssistant && showDebug) ...[
              const SizedBox(height: 6),
              Container(
                padding: const AppSpacingInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.hexFFF8FAFF,
                  borderRadius: AppRadius.circular(10),
                  border: Border.all(color: AppColors.surfaceBorder),
                ),
                child: Text(
                  'DEBUG • intent=${message.intent} • recs=${message.recommendations.length} • matches=${message.matches.length} • feedback=${message.feedback == null ? "-" : (message.feedback! ? "up" : "down")}',
                  style: const AppTextStyles.style(
                    color: AppColors.textGrey,
                    fontWeight: FontWeight.w600,
                    fontSize: 11.2,
                  ),
                ),
              ),
            ],
            if (isAssistant && quickActions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: quickActions
                    .map(
                      (action) => _QuickPromptChip(
                        label: action.label,
                        onTap: () => onQuickActionTap(action.prompt),
                      ),
                    )
                    .toList(),
              ),
            ],
            if (message.canCopyDraftMessage) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: message.text));
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Message copié')),
                  );
                },
                icon: const Icon(Icons.copy_rounded, size: 16),
                label: const Text('Copy'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  padding: const AppSpacingInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  minimumSize: Size.zero,
                ),
              ),
            ],
            if (isAssistant) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton.icon(
                    onPressed: () => onFeedback(true),
                    icon: Icon(
                      Icons.thumb_up_alt_rounded,
                      size: 16,
                      color: message.feedback == true
                          ? AppColors.primary
                          : AppColors.textGrey,
                    ),
                    label: Text(
                      'Utile',
                      style: AppTextStyles.style(
                        color: message.feedback == true
                            ? AppColors.primary
                            : AppColors.textGrey,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  TextButton.icon(
                    onPressed: () => onFeedback(false),
                    icon: Icon(
                      Icons.thumb_down_alt_rounded,
                      size: 16,
                      color: message.feedback == false
                          ? AppColors.hexFFDC2626
                          : AppColors.textGrey,
                    ),
                    label: Text(
                      'Pas utile',
                      style: AppTextStyles.style(
                        color: message.feedback == false
                            ? AppColors.hexFFDC2626
                            : AppColors.textGrey,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              if (message.feedback == false &&
                  message.feedbackReason != null &&
                  message.feedbackReason!.trim().isNotEmpty)
                Padding(
                  padding: const AppSpacingInsets.only(left: 8, top: 2),
                  child: Text(
                    'Raison: ${message.feedbackReason}',
                    style: const AppTextStyles.style(
                      color: AppColors.textGrey,
                      fontWeight: FontWeight.w600,
                      fontSize: 11.5,
                    ),
                  ),
                ),
            ],
            if (message.recommendations.isNotEmpty) ...[
              const SizedBox(height: 12),
              ...message.recommendations.map(
                (item) => Padding(
                  padding: const AppSpacingInsets.only(bottom: 10),
                  child: _RecommendationCard(
                    recommendation: item,
                    language: message.language,
                    onDetailsTap: () => onPropertyTap(item.property),
                    onBookingTap: () => onBookingTap(item.property),
                  ),
                ),
              ),
            ],
            if (isAssistant && message.matches.isNotEmpty) ...[
              const SizedBox(height: 12),
              ...(() {
                final sorted = List<AssistantApiMatch>.from(message.matches)
                  ..sort((a, b) {
                    final sa = a.roommateMatchScore ?? a.score;
                    final sb = b.roommateMatchScore ?? b.score;
                    return sb.compareTo(sa);
                  });
                final displayable = sorted.where((m) {
                  final s = m.roommateMatchScore ?? m.score;
                  return s > 0 || m.matchedCriteria.isNotEmpty;
                }).toList(growable: false);
                return displayable;
              })().asMap().entries.map(
                (entry) => Padding(
                  padding: const AppSpacingInsets.only(bottom: 10),
                  child: _ColocationMatchCard(
                    match: entry.value,
                    language: message.language,
                    isTopMatch: entry.key == 0,
                    onViewProfileTap: () async {
                      await onViewMatchProfileTap(entry.value);
                    },
                    onContactTap: () async {
                      await onContactMatchTap(entry.value);
                    },
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<_AssistantQuickAction> _buildDynamicQuickActions(
    AssistantChatMessage msg,
  ) {
    if (!msg.isAssistant) return const [];
    final isRoommateMode = msg.intent == 'recommend_roommates' ||
        msg.intent == 'AFTER_MATCH_FOUND_SHOW' ||
        msg.intent == 'binomeSearch' ||
        msg.intent == 'binomeBest' ||
        msg.intent == 'binomeWhy' ||
        msg.intent == 'binomeCompare';
    if (isRoommateMode) {
      final hasMatches = msg.matches.isNotEmpty;
      return hasMatches
          ? const [
              _AssistantQuickAction(
                label: 'Comparer top 2',
                prompt: 'compare binome top 2',
              ),
              _AssistantQuickAction(
                label: 'Pourquoi 1er?',
                prompt: '3lech hedha compatible?',
              ),
            ]
          : const [
              _AssistantQuickAction(
                label: 'Elargir recherche',
                prompt: 'ok élargir recherche binome',
              ),
              _AssistantQuickAction(
                label: 'Changer budget',
                prompt: 'binome budget 300',
              ),
            ];
    }
    final recommendations = msg.recommendations;
    final lowerText = msg.text.toLowerCase();
    final actions = <_AssistantQuickAction>[];

    final noResultSignal =
        lowerText.contains('aucun logement') ||
        lowerText.contains('pas trouve') ||
        lowerText.contains('pas trouvé') ||
        lowerText.contains('no result');
    if (noResultSignal) {
      actions.add(
        const _AssistantQuickAction(
          label: 'Villes proches',
          prompt: 'ok villes proches',
        ),
      );
    }

    final hasBudgetTension = recommendations.any(
      (r) => (r.budgetMatchScore ?? 100) < 100,
    );
    if (hasBudgetTension || lowerText.contains('budget')) {
      actions.add(
        const _AssistantQuickAction(
          label: '+100dt budget',
          prompt: 'ok wassa3 budget +100dt',
        ),
      );
    }

    String? firstMissing;
    for (final rec in recommendations) {
      for (final missing in rec.missingFilters) {
        final value = missing.trim();
        if (value.isNotEmpty) {
          firstMissing = value;
          break;
        }
      }
      if (firstMissing != null) break;
    }
    if (firstMissing != null) {
      actions.add(
        _AssistantQuickAction(
          label: 'Enlever "$firstMissing"',
          prompt: 'ok enleve $firstMissing',
        ),
      );
    } else if (recommendations.isNotEmpty) {
      actions.add(
        const _AssistantQuickAction(
          label: 'Enlever 1 filtre',
          prompt: 'ok enleve parking',
        ),
      );
    }

    final hasStudio = recommendations.any(
      (r) => r.property.type.toLowerCase().contains('studio'),
    );
    final hasAppartement = recommendations.any(
      (r) => r.property.type.toLowerCase().contains('appartement'),
    );
    if (hasStudio && !hasAppartement) {
      actions.add(
        const _AssistantQuickAction(
          label: 'Voir appartements',
          prompt: 'ok type appartement',
        ),
      );
    } else if (hasAppartement && !hasStudio) {
      actions.add(
        const _AssistantQuickAction(
          label: 'Voir studios',
          prompt: 'ok type studio',
        ),
      );
    }

    if (actions.length > 3) return actions.take(3).toList(growable: false);
    return actions;
  }
}

class _AssistantQuickAction {
  const _AssistantQuickAction({required this.label, required this.prompt});

  final String label;
  final String prompt;
}

class _FeedbackReasonSheet extends StatelessWidget {
  const _FeedbackReasonSheet();

  @override
  Widget build(BuildContext context) {
    final reasons = <String>[
      'Résultat hors sujet',
      'Distance pas correcte',
      'Budget pas respecté',
      'Réponse pas claire',
    ];
    return SafeArea(
      child: Padding(
        padding: const AppSpacingInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pourquoi ce n’est pas utile ?',
              style: AppTextStyles.style(
                color: AppColors.textDark,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 10),
            ...reasons.map(
              (reason) => Padding(
                padding: const AppSpacingInsets.only(bottom: 8),
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(reason),
                  child: Text(reason),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AssistantDebugStatsCard extends StatelessWidget {
  const _AssistantDebugStatsCard({
    required this.stats,
    required this.onCopyJson,
  });

  final Map<String, dynamic> stats;
  final Future<void> Function() onCopyJson;

  @override
  Widget build(BuildContext context) {
    final topIntents =
        (stats['topIntents'] as List?)?.whereType<Map>().toList() ?? const [];
    final topReasons =
        (stats['topReasons'] as List?)?.whereType<Map>().toList() ?? const [];
    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.hexFFF8FAFF,
        borderRadius: AppRadius.circular(14),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'DEBUG Analytics',
            style: AppTextStyles.style(
              color: AppColors.textDark,
              fontWeight: FontWeight.w800,
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onCopyJson,
              icon: const Icon(Icons.copy_rounded, size: 14),
              label: const Text('Copier JSON'),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'assistant=${stats['assistantMessages'] ?? 0} • utile=${stats['helpful'] ?? 0} • pas_utile=${stats['notHelpful'] ?? 0} • no_result=${stats['noResult'] ?? 0}',
            style: const AppTextStyles.style(
              color: AppColors.textGrey,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (topIntents.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Top intents: ${topIntents.map((e) => '${e['key']}:${e['count']}').join(' | ')}',
              style: const AppTextStyles.style(
                color: AppColors.textGrey,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (topReasons.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Top raisons: ${topReasons.map((e) => '${e['key']}:${e['count']}').join(' | ')}',
              style: const AppTextStyles.style(
                color: AppColors.textGrey,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ColocationMatchCard extends StatelessWidget {
  const _ColocationMatchCard({
    required this.match,
    required this.language,
    this.isTopMatch = false,
    required this.onViewProfileTap,
    required this.onContactTap,
  });

  final AssistantApiMatch match;
  final AssistantUiLanguage language;
  final bool isTopMatch;
  final Future<void> Function() onViewProfileTap;
  final Future<void> Function() onContactTap;

  @override
  Widget build(BuildContext context) {
    final compatibility = match.roommateMatchScore ?? match.score;
    final adviceLabel = _adviceLabelByScore(compatibility);
    final adviceIcon = compatibility >= 75
        ? Icons.check_circle_rounded
        : compatibility >= 50
            ? Icons.warning_amber_rounded
            : Icons.cancel_rounded;
    final adviceColor = match.adviceStatus == "recommended"
        ? AppColors.hexFF16A34A
        : match.adviceStatus == "caution"
            ? AppColors.hexFFF59E0B
            : AppColors.hexFFDC2626;
    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(16),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      match.name.trim().isEmpty ? "Etudiant" : match.name,
                      style: const AppTextStyles.style(
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      match.budget == null
                          ? match.city
                          : "${match.city} • ${match.budget}dt",
                      style: const AppTextStyles.style(
                        color: AppColors.textGrey,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const AppSpacingInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.hexFFF1F4FF,
                  borderRadius: AppRadius.circular(999),
                ),
                child: Text(
                  "$compatibility%",
                  style: const AppTextStyles.style(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            padding: const AppSpacingInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.hexFFF8FAFF,
              borderRadius: AppRadius.circular(999),
              border: Border.all(color: AppColors.surfaceBorder),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(adviceIcon, size: 14, color: adviceColor),
                const SizedBox(width: 4),
                Text(
                  adviceLabel,
                  style: const AppTextStyles.style(
                    color: AppColors.textDark,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _compatibilityExplanation(
              language: language,
              score: compatibility,
              missingCriteria: match.missingCriteria,
              matchedCriteria: match.matchedCriteria,
            ),
            style: const AppTextStyles.style(
              color: AppColors.textGrey,
              fontWeight: FontWeight.w600,
              fontSize: 11.5,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () async {
                    await onViewProfileTap();
                  },
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.primary),
                  ),
                  child: Text(_secondaryActionLabel(compatibility)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: () async {
                    await onContactTap();
                  },
                  child: Text(_primaryActionLabel(compatibility)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _adviceLabelByScore(int score) {
    if (score >= 75) return '✅ Recommandé';
    if (score >= 50) return '⚠️ À discuter';
    return '❌ À éviter';
  }

  String _primaryActionLabel(int score) {
    return 'Contacter';
  }

  String _secondaryActionLabel(int score) {
    if (score >= 80) return _viewProfileLabel();
    if (score >= 50) return _viewProfileLabel();
    return _viewProfileLabel();
  }

  String _viewProfileLabel() {
    if (language == AssistantUiLanguage.tunisianArabic) return 'شوف profil';
    if (language == AssistantUiLanguage.tunisianLatin) return 'Chouf profil';
    return 'Voir profil';
  }

  String _compatibilityExplanation({
    required AssistantUiLanguage language,
    required int score,
    required List<String> missingCriteria,
    required List<String> matchedCriteria,
  }) {
    final parts = <String>[];
    for (final c in matchedCriteria) {
      final v = c.trim();
      if (v.isNotEmpty) parts.add(v);
      if (parts.length >= 5) break;
    }
    if (parts.isEmpty) {
      parts.add('Même ville');
      parts.add('budget proche');
    }
    final reasons = parts.join(', ');
    final gaps = <String>[];
    for (final c in missingCriteria) {
      final v = c.trim();
      if (v.isNotEmpty) gaps.add(v);
      if (gaps.length >= 4) break;
    }
    if (gaps.isEmpty) {
      return 'Compatible avec toi à $score%: $reasons.';
    }
    return 'Compatible avec toi à $score%: $reasons. Différences: ${gaps.join(', ')}.';
  }
}

class _CancelOptionsCard extends StatelessWidget {
  const _CancelOptionsCard({required this.options, required this.onTapOption});

  final List<AssistantApiOption> options;
  final void Function(AssistantApiOption option)? onTapOption;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.hexFFF1F4FF,
        borderRadius: AppRadius.circular(14),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Choisis la reservation a annuler',
            style: AppTextStyles.style(
              color: AppColors.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          ...options.map(
            (option) => Padding(
              padding: const AppSpacingInsets.only(bottom: 8),
              child: OutlinedButton(
                onPressed: onTapOption == null
                    ? null
                    : () => onTapOption!(option),
                child: Text(
                  option.city == null || option.city!.trim().isEmpty
                      ? 'Annuler ${option.title}'
                      : 'Annuler ${option.title} (${option.city})',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CancellationConfirmationCard extends StatelessWidget {
  const _CancellationConfirmationCard({
    required this.title,
    required this.onConfirm,
    required this.onCancel,
  });

  final String? title;
  final VoidCallback? onConfirm;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.hexFFF1F4FF,
        borderRadius: AppRadius.circular(14),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title == null
                ? 'Tu veux confirmer cette annulation ?'
                : 'Tu veux annuler "$title" ?',
            style: const AppTextStyles.style(
              color: AppColors.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onCancel,
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.primary),
                  ),
                  child: const Text('Annuler'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: onConfirm,
                  child: const Text('Confirmer'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BookingConfirmationCard extends StatelessWidget {
  const _BookingConfirmationCard({
    required this.title,
    required this.onConfirm,
    required this.onCancel,
  });

  final String? title;
  final VoidCallback? onConfirm;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.hexFFF1F4FF,
        borderRadius: AppRadius.circular(14),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title == null
                ? 'Tu veux confirmer la reservation ?'
                : 'Confirmer la reservation pour "$title" ?',
            style: const AppTextStyles.style(
              color: AppColors.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onCancel,
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.primary),
                  ),
                  child: const Text('Annuler'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: onConfirm,
                  child: const Text('Confirmer'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FeedbackActionConfirmationCard extends StatelessWidget {
  const _FeedbackActionConfirmationCard({
    required this.title,
    required this.onConfirm,
    required this.onCancel,
  });

  final String? title;
  final VoidCallback? onConfirm;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.hexFFF1F4FF,
        borderRadius: AppRadius.circular(14),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title == null
                ? 'Tu veux appliquer cette correction ?'
                : 'Appliquer: $title ?',
            style: const AppTextStyles.style(
              color: AppColors.textDark,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onCancel,
                  child: const Text('Non'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: onConfirm,
                  child: const Text('Oui'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({
    required this.recommendation,
    required this.language,
    required this.onDetailsTap,
    required this.onBookingTap,
  });

  final AssistantRecommendation recommendation;
  final AssistantUiLanguage language;
  final VoidCallback onDetailsTap;
  final VoidCallback onBookingTap;

  @override
  Widget build(BuildContext context) {
    final property = recommendation.property;
    final campusDistanceKm = property.campusDistanceKm;
    final parsedDistanceFromText = _extractKmFromDistanceText(property.distance);
    final effectiveDistanceKm = campusDistanceKm ?? parsedDistanceFromText;
    final distanceLabel = campusDistanceKm != null
        ? 'distance fac ${campusDistanceKm.toStringAsFixed(1)} km'
        : (effectiveDistanceKm != null
              ? 'distance fac ${effectiveDistanceKm.toStringAsFixed(1)} km'
              : null);
    final proximityScore25 =
        recommendation.locationMatchScore ??
        _extractProximityScore25() ??
        _proximityScoreFromCampusDistance(effectiveDistanceKm);
    final visualScore = _computeVisualScore(
      filterScore100: recommendation.filterMatchScore,
      budgetScore100: recommendation.budgetMatchScore,
      proximityScore25: proximityScore25,
      fallback: (recommendation.globalScore ?? recommendation.score).round(),
    );
    final isColocationType = property.type.toLowerCase().contains('coloc');
    final hasRequestedFilters =
        recommendation.matchedFilters.isNotEmpty ||
        recommendation.missingFilters.isNotEmpty;
    return Container(
      padding: const AppSpacingInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(20),
        border: Border.all(color: AppColors.surfaceBorder),
        boxShadow: [
          AppShadows.custom(
            color: AppColors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  borderRadius: AppRadius.circular(16),
                  gradient: const LinearGradient(
                    colors: [AppColors.hexFFEAF0FF, AppColors.hexFFF8FAFF],
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  property.type.trim().isEmpty
                      ? 'S'
                      : property.type.trim()[0].toUpperCase(),
                  style: const AppTextStyles.style(
                    color: AppColors.primary,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      property.nom,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const AppTextStyles.style(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${property.prix} dt • ${property.lieu}',
                      style: const AppTextStyles.style(
                        color: AppColors.textGrey,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (distanceLabel != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        distanceLabel,
                        style: const AppTextStyles.style(
                          color: AppColors.textGrey,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    if (effectiveDistanceKm != null || proximityScore25 != null) ...[
                      Text(
                        'Distance fac ${(effectiveDistanceKm ?? 0).toStringAsFixed(1)} km, score proximite ${proximityScore25 ?? 0}/25.',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const AppTextStyles.style(
                          color: AppColors.textDark,
                          fontSize: 11.8,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                    ] else ...[
                      const Text(
                        'Distance fac non disponible.',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.style(
                          color: AppColors.textGrey,
                          fontSize: 11.8,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                    if (hasRequestedFilters) ...[
                      Container(
                        padding: const AppSpacingInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.hexFFF1F4FF,
                          borderRadius: AppRadius.circular(999),
                        ),
                        child: Text(
                          isColocationType
                              ? 'Matching colocation: $visualScore%'
                              : recommendation.filterMatchScore > 0
                              ? 'Match filtres: ${recommendation.filterMatchScore}%'
                              : '${recommendation.score.round()}%',
                          style: const AppTextStyles.style(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w800,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children:
                          (recommendation.matchedFilters.isNotEmpty
                                  ? recommendation.matchedFilters
                                  : recommendation.reasons.take(3).toList())
                              .map((reason) {
                        return Container(
                          padding: const AppSpacingInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.hexFFF1F4FF,
                            borderRadius: AppRadius.circular(999),
                          ),
                          child: Text(
                            reason,
                            style: const AppTextStyles.style(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w700,
                              fontSize: 11.5,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    if (recommendation.missingFilters.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Manque: ${recommendation.missingFilters.join(', ')}',
                        style: const AppTextStyles.style(
                          color: AppColors.textGrey,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    if (recommendation.shortReason != null &&
                        recommendation.shortReason!.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        recommendation.shortReason!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const AppTextStyles.style(
                          color: AppColors.textDark,
                          fontSize: 11.8,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      'Score: $visualScore • Filtres ${recommendation.filterMatchScore}% • Budget ${recommendation.budgetMatchScore ?? '-'}/100 • Proximité ${proximityScore25 ?? '-'}/25',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const AppTextStyles.style(
                        color: AppColors.textGrey,
                        fontSize: 11.2,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onDetailsTap,
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.primary),
                  ),
                  child: const Text('Voir details'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: onBookingTap,
                  child: const Text('Reserver'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  int? _extractProximityScore25() {
    final blob = '${recommendation.shortReason ?? ''} ${recommendation.reasons.join(' ')}';
    final m = RegExp(r'score proximite\s*(\d{1,2})\s*/\s*25').firstMatch(blob.toLowerCase());
    if (m == null) return null;
    return int.tryParse(m.group(1) ?? '');
  }

  int? _proximityScoreFromCampusDistance(double? distanceKm) {
    if (distanceKm == null || !distanceKm.isFinite || distanceKm < 0) return null;
    if (distanceKm <= 0.5) return 25;
    if (distanceKm <= 1) return 20;
    if (distanceKm <= 2) return 15;
    if (distanceKm <= 5) return 10;
    if (distanceKm <= 8) return 5;
    return 0;
  }

  double? _extractKmFromDistanceText(String? raw) {
    final value = (raw ?? '').trim().toLowerCase();
    if (value.isEmpty) return null;
    final match = RegExp(r'(\d+(?:\.\d+)?)\s*km').firstMatch(value);
    if (match == null) return null;
    return double.tryParse(match.group(1) ?? '');
  }

  int _computeVisualScore({
    required int filterScore100,
    required int? budgetScore100,
    required int? proximityScore25,
    required int fallback,
  }) {
    final available = <String, double>{'filter': filterScore100.toDouble()};
    const baseWeights = <String, double>{
      'filter': 0.5,
      'budget': 0.3,
      'proximity': 0.2,
    };
    if (budgetScore100 != null) {
      available['budget'] = budgetScore100.toDouble();
    }
    if (proximityScore25 != null) {
      // Convert 0..25 proximity score to 0..100 scale for consistent weighting.
      available['proximity'] = (proximityScore25 * 4).toDouble();
    }

    final weightSum = available.keys.fold<double>(
      0,
      (sum, key) => sum + (baseWeights[key] ?? 0),
    );
    if (weightSum <= 0) return fallback.clamp(0, 100);

    var total = 0.0;
    for (final entry in available.entries) {
      final w = (baseWeights[entry.key] ?? 0) / weightSum;
      total += w * entry.value;
    }
    return total.round().clamp(0, 100);
  }
}

class _QuickPromptChip extends StatelessWidget {
  const _QuickPromptChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const AppSpacingInsets.only(right: 10),
      child: ActionChip(
        onPressed: onTap,
        backgroundColor: AppColors.hexFFF1F4FF,
        side: const BorderSide(color: AppColors.surfaceBorder),
        label: Text(
          label,
          style: const AppTextStyles.style(
            color: AppColors.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _IconShell extends StatelessWidget {
  const _IconShell({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      borderRadius: AppRadius.circular(16),
      child: InkWell(
        borderRadius: AppRadius.circular(16),
        onTap: onTap,
        child: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            borderRadius: AppRadius.circular(16),
            border: Border.all(color: AppColors.surfaceBorder),
          ),
          child: Icon(icon, color: AppColors.textDark, size: 20),
        ),
      ),
    );
  }
}

