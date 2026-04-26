import 'package:flutter/material.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/views/assistant/assistant_api_service.dart';
import 'package:smartstay/views/assistant/assistant_engine.dart';
import 'package:smartstay/views/assistant/assistant_memory_store.dart';
import 'package:smartstay/views/home/property.dart';
import 'package:smartstay/views/home/property_details_page.dart';
import 'package:smartstay/views/home/property_filter.dart';

class AssistantPage extends StatefulWidget {
  const AssistantPage({
    super.key,
    required this.properties,
    required this.activeFilter,
    required this.memoryStore,
    this.onPropertyOpened,
  });

  final List<Property> properties;
  final PropertyFilter activeFilter;
  final AssistantMemoryStore memoryStore;
  final Future<void> Function(Property property)? onPropertyOpened;

  @override
  State<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends State<AssistantPage> {
  final AssistantApiService _apiService = AssistantApiService();
  final AssistantEngine _engine = AssistantEngine();
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  bool _isPreparing = true;
  bool _isSending = false;
  AssistantMemorySnapshot? _memory;
  final List<_AssistantMessage> _messages = [];

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    final memory = await widget.memoryStore.load(widget.properties);
    final welcome = _engine.buildWelcome(
      properties: widget.properties,
      activeFilter: widget.activeFilter,
      memory: memory,
    );

    if (!mounted) return;
    setState(() {
      _memory = memory;
      _isPreparing = false;
      _messages.add(
        _AssistantMessage.assistant(
          text: welcome.message,
          recommendations: welcome.recommendations,
        ),
      );
    });
  }

  Future<void> _sendMessage([String? quickPrompt]) async {
    final text = (quickPrompt ?? _controller.text).trim();
    final memory = _memory;
    if (text.isEmpty || memory == null || _isSending) return;

    _controller.clear();
    await widget.memoryStore.recordSearch(text);

    final refreshedMemory = await widget.memoryStore.load(widget.properties);
    final fallbackReply = _engine.respond(
      message: text,
      properties: widget.properties,
      activeFilter: widget.activeFilter,
      memory: refreshedMemory,
    );

    if (!mounted) return;
    setState(() {
      _isSending = true;
      _memory = refreshedMemory;
      _messages.add(_AssistantMessage.user(text: text));
    });

    String assistantText;
    bool usedFallback = false;
    List<AssistantRecommendation> backendRecommendations = const [];
    try {
      final apiResult = await _apiService.sendMessage(text);
      assistantText = apiResult.answer;
      backendRecommendations = _mapBackendRecommendations(
        apiResult.recommendations,
      );
    } catch (_) {
      usedFallback = true;
      assistantText = fallbackReply.message;
    }

    if (!mounted) return;
    setState(() {
      _isSending = false;
      _messages.add(
        _AssistantMessage.assistant(
          text: assistantText,
          recommendations: usedFallback
              ? fallbackReply.recommendations
              : backendRecommendations,
        ),
      );
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 240,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    });
  }

  List<AssistantRecommendation> _mapBackendRecommendations(
    List<AssistantApiRecommendation> apiRecommendations,
  ) {
    if (apiRecommendations.isEmpty) return const [];

    final byLogementId = <int, Property>{
      for (final property in widget.properties) property.logementId: property,
    };

    final mapped = <AssistantRecommendation>[];

    for (final item in apiRecommendations.take(5)) {
      final property = byLogementId[item.logementId];
      if (property == null) continue;

      mapped.add(
        AssistantRecommendation(
          property: property,
          score: item.relevanceScore ?? 0,
          reasons: item.reasons.isEmpty
              ? const ['pertinent pour ton profil']
              : item.reasons,
        ),
      );
    }

    return mapped;
  }

  Future<void> _openProperty(Property property) async {
    await widget.memoryStore.recordViewedProperty(property);
    await widget.onPropertyOpened?.call(property);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DetailsPage(property: property)),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                  const SizedBox(width: 46),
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
                      'Je peux recommander des logements, expliquer mes choix et t’aider à cibler ton budget, ta zone et le bon type de logement.',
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
            const SizedBox(height: 14),
            SizedBox(
              height: 40,
              child: ListView(
                padding: const AppSpacingInsets.symmetric(horizontal: 18),
                scrollDirection: Axis.horizontal,
                children: [
                  _QuickPromptChip(
                    label: 'Studio < 300 dt',
                    onTap: () => _sendMessage('Je cherche un studio à moins de 300 dt'),
                  ),
                  _QuickPromptChip(
                    label: 'Près de l’université',
                    onTap: () => _sendMessage('Je veux un logement proche de l’université'),
                  ),
                  _QuickPromptChip(
                    label: 'Disponible maintenant',
                    onTap: () => _sendMessage('Montre-moi des logements disponibles maintenant'),
                  ),
                  _QuickPromptChip(
                    label: 'Pourquoi ce choix ?',
                    onTap: () => _sendMessage('Pourquoi recommandes-tu ces logements ?'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: _isPreparing
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.separated(
                      controller: _scrollController,
                      padding: const AppSpacingInsets.fromLTRB(18, 0, 18, 18),
                      physics: const BouncingScrollPhysics(),
                      itemCount: _messages.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 14),
                      itemBuilder: (context, index) {
                        final message = _messages[index];
                        return _AssistantBubble(
                          message: message,
                          onPropertyTap: _openProperty,
                        );
                      },
                    ),
            ),
            Container(
              padding: const AppSpacingInsets.fromLTRB(18, 12, 18, 18),
              decoration: const BoxDecoration(
                color: AppColors.white,
                border: Border(
                  top: BorderSide(color: AppColors.surfaceBorder),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const AppSpacingInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: AppColors.hexFFF8FAFF,
                        borderRadius: AppRadius.circular(18),
                        border: Border.all(color: AppColors.surfaceBorder),
                      ),
                    child: TextField(
                        controller: _controller,
                        enabled: !_isSending,
                        onSubmitted: (_) => _sendMessage(),
                        decoration: const InputDecoration(
                          hintText: 'Pose ta question à l’assistant IA...',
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
                      onPressed: _isSending ? null : _sendMessage,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadius.circular(18),
                        ),
                      ),
                      child: _isSending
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
                          : const Icon(Icons.send_rounded, color: AppColors.white),
                    ),
                  ),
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
  });

  final _AssistantMessage message;
  final Future<void> Function(Property property) onPropertyTap;

  @override
  Widget build(BuildContext context) {
    final isAssistant = message.role == _AssistantRole.assistant;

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
            if (message.recommendations.isNotEmpty) ...[
              const SizedBox(height: 12),
              ...message.recommendations.map(
                (item) => Padding(
                  padding: const AppSpacingInsets.only(bottom: 10),
                  child: _RecommendationCard(
                    recommendation: item,
                    onTap: () => onPropertyTap(item.property),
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

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({
    required this.recommendation,
    required this.onTap,
  });

  final AssistantRecommendation recommendation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final property = recommendation.property;
    return Material(
      color: AppColors.transparent,
      child: InkWell(
        borderRadius: AppRadius.circular(20),
        onTap: onTap,
        child: Container(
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
          child: Row(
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
        ),
      ),
    );
  }
}

class _QuickPromptChip extends StatelessWidget {
  const _QuickPromptChip({
    required this.label,
    required this.onTap,
  });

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
  const _IconShell({
    required this.icon,
    required this.onTap,
  });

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

enum _AssistantRole { user, assistant }

class _AssistantMessage {
  const _AssistantMessage({
    required this.role,
    required this.text,
    this.recommendations = const [],
  });

  factory _AssistantMessage.user({required String text}) {
    return _AssistantMessage(role: _AssistantRole.user, text: text);
  }

  factory _AssistantMessage.assistant({
    required String text,
    List<AssistantRecommendation> recommendations = const [],
  }) {
    return _AssistantMessage(
      role: _AssistantRole.assistant,
      text: text,
      recommendations: recommendations,
    );
  }

  final _AssistantRole role;
  final String text;
  final List<AssistantRecommendation> recommendations;
}

