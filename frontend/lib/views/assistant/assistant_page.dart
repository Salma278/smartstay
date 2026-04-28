import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/views/assistant/assistant_api_service.dart';
import 'package:smartstay/views/assistant/assistant_engine.dart';
import 'package:smartstay/views/assistant/provider/assistant_provider.dart';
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
  final ScrollController _scrollController = ScrollController();

  int _lastRenderedMessageCount = 0;

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage([String? quickPrompt]) async {
    final provider = context.read<AssistantProvider>();
    final text = (quickPrompt ?? _controller.text).trim();
    if (text.isEmpty) return;

    provider.setVoiceTextResult(text);
    _controller.clear();
    await provider.sendMessage(text);
  }

  Future<void> _openProperty(Property property) async {
    await widget.onPropertyOpened?.call(property);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DetailsPage(property: property)),
    );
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
                          onPropertyTap: _openProperty,
                          onBookingTap: (property) => context
                              .read<AssistantProvider>()
                              .requestBooking(property.logementId),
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
    required this.onPropertyTap,
    required this.onBookingTap,
  });

  final AssistantChatMessage message;
  final Future<void> Function(Property property) onPropertyTap;
  final void Function(Property property) onBookingTap;

  @override
  Widget build(BuildContext context) {
    final isAssistant = message.isAssistant;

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
            if (message.recommendations.isNotEmpty) ...[
              const SizedBox(height: 12),
              ...message.recommendations.map(
                (item) => Padding(
                  padding: const AppSpacingInsets.only(bottom: 10),
                  child: _RecommendationCard(
                    recommendation: item,
                    onDetailsTap: () => onPropertyTap(item.property),
                    onBookingTap: () => onBookingTap(item.property),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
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

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({
    required this.recommendation,
    required this.onDetailsTap,
    required this.onBookingTap,
  });

  final AssistantRecommendation recommendation;
  final VoidCallback onDetailsTap;
  final VoidCallback onBookingTap;

  @override
  Widget build(BuildContext context) {
    final property = recommendation.property;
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
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: recommendation.reasons.take(3).map((reason) {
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
