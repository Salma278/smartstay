import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/utils/error_formatter.dart';
import 'package:smartstay/core/utils/auth_flow.dart';
import 'package:smartstay/views/chat/message_page.dart';
import 'package:smartstay/views/home/property.dart';
import 'package:smartstay/widgets/cards/facility_chip.dart';
import 'package:smartstay/widgets/cards/property_ui_constants.dart';
import 'package:url_launcher/url_launcher.dart';

class DetailsPage extends StatefulWidget {
  const DetailsPage({super.key, required this.property});

  final Property property;

  @override
  State<DetailsPage> createState() => _DetailsPageState();
}

class _DetailsPageState extends State<DetailsPage> {
  final _getSavedSessionUseCase =
      InjectionContainer.I.auth.getSavedSessionUseCase;
  late double _displayRating;
  bool _isOwnerSession = false;
  bool _isOwnListing = false;

  @override
  void initState() {
    super.initState();
    _displayRating = widget.property.note;
    _loadSession();
  }

  Future<void> _loadSession() async {
    final session = await _getSavedSessionUseCase();
    if (!mounted) return;
    final userId = session?.userId;
    final ownerId = widget.property.ownerId;
    setState(() {
      _isOwnerSession = session?.isOwner == true;
      _isOwnListing =
          userId != null &&
          ownerId != null &&
          userId > 0 &&
          ownerId > 0 &&
          userId == ownerId;
    });
  }

  Future<void> _openConversation(BuildContext context) async {
    final allowed = await AuthFlow.ensureAuthenticated(
      context,
      requestedRoute: '/NavigatorScreen',
    );
    if (!allowed) return;
    if (!context.mounted) return;

    final messageController = TextEditingController();
    final createOrGetConversationUseCase =
        InjectionContainer.I.chat.createOrGetConversationUseCase;

    final initialMessage = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        final media = MediaQuery.of(sheetContext);
        return AnimatedPadding(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const AppSpacingInsets.fromLTRB(20, 20, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Center(
                    child: SizedBox(width: 56, child: Divider(thickness: 4)),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const AppSpacingInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.hexFFE9F0FF, AppColors.hexFFF8FBFF],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: AppRadius.circular(24),
                      border: Border.all(color: AppColors.hexFFDDE7FF),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              height: 52,
                              width: 52,
                              decoration: BoxDecoration(
                                color: AppColors.white,
                                borderRadius: AppRadius.circular(16),
                              ),
                              child: const Icon(
                                Icons.mark_chat_unread_rounded,
                                color: PropertyUiConstants.primaryColor,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Demande de contact',
                                    style: AppTextStyles.style(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    widget.property.nom,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const AppTextStyles.style(
                                      color: PropertyUiConstants.textGrey,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Le propriétaire recevra ton invitation, pourra consulter ton profil, puis accepter ou refuser avant l’ouverture du chat.',
                          style: AppTextStyles.style(height: 1.6),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _SheetPill(label: widget.property.lieu),
                            _SheetPill(
                              label: '${widget.property.prix} dt / mois',
                            ),
                            _SheetPill(
                              label: _displayRating > 0
                                  ? 'Note ${_displayRating.toStringAsFixed(1)}'
                                  : 'Nouveau logement',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: messageController,
                    maxLines: 5,
                    decoration: InputDecoration(
                      hintText:
                          'Présente-toi, explique ton besoin et propose éventuellement une visite...',
                      filled: true,
                      fillColor: AppColors.hexFFF9FBFF,
                      border: OutlineInputBorder(
                        borderRadius: AppRadius.circular(16),
                        borderSide: const BorderSide(
                          color: AppColors.hexFFE1E8F7,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: AppRadius.circular(16),
                        borderSide: const BorderSide(
                          color: AppColors.hexFFE1E8F7,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: () {
                        FocusManager.instance.primaryFocus?.unfocus();
                        Navigator.of(
                          sheetContext,
                        ).pop(messageController.text.trim());
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: PropertyUiConstants.primaryColor,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadius.circular(18),
                        ),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.send_rounded,
                            color: AppColors.white,
                            size: 18,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Envoyer la demande',
                            style: AppTextStyles.style(
                              color: AppColors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    // Let the bottom-sheet closing animation finish before disposing
    // the controller to avoid "used after dispose" during teardown.
    await Future<void>.delayed(const Duration(milliseconds: 280));
    messageController.dispose();

    if (!mounted) return;
    if (initialMessage == null || initialMessage.trim().isEmpty) {
      return;
    }

    try {
      final conversation = await createOrGetConversationUseCase(
        logementId: widget.property.logementId,
        initialMessage: initialMessage,
      );

      if (!context.mounted) return;
      final navigator = Navigator.of(context);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await WidgetsBinding.instance.endOfFrame;
      if (!context.mounted) return;
      await navigator.push(
        MaterialPageRoute(
          builder: (_) => ChatConversationPage(chat: conversation),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      if (AuthFlow.isSessionExpiredError(error)) {
        await AuthFlow.logoutAndRedirectToLogin(
          context,
          message: 'Session expirée. Reconnecte-toi pour continuer.',
        );
        return;
      }
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger?.showSnackBar(
        SnackBar(content: Text(ErrorFormatter.message(error))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final property = widget.property;
    final gallery = property.imageUrls.isNotEmpty
        ? property.imageUrls
        : (property.imageUrl.isNotEmpty
              ? [property.imageUrl]
              : const <String>[]);

    return Scaffold(
      backgroundColor: PropertyUiConstants.bgColor,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 320,
            pinned: true,
            backgroundColor: AppColors.white,
            leading: Padding(
              padding: const AppSpacingInsets.all(8),
              child: Material(
                color: AppColors.white.withValues(alpha: 0.92),
                borderRadius: AppRadius.circular(14),
                child: InkWell(
                  borderRadius: AppRadius.circular(14),
                  onTap: () => Navigator.pop(context),
                  child: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: PropertyUiConstants.textDark,
                    size: 20,
                  ),
                ),
              ),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: _PropertyGallery(imageUrls: gallery),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const AppSpacingInsets.fromLTRB(18, 20, 18, 30),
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
                              property.nom,
                              style: const AppTextStyles.style(
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                color: PropertyUiConstants.textDark,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                const Icon(
                                  Icons.location_on_outlined,
                                  size: 18,
                                  color: PropertyUiConstants.textGrey,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    property.lieu,
                                    style: const AppTextStyles.style(
                                      fontWeight: FontWeight.w600,
                                      color: PropertyUiConstants.textGrey,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              property.distance,
                              style: const AppTextStyles.style(
                                fontWeight: FontWeight.w600,
                                color: PropertyUiConstants.textGrey,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const AppSpacingInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.hexFFF1F4FF,
                          borderRadius: AppRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              size: 18,
                              color: AppColors.hexFFFFB800,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _displayRating > 0
                                  ? _displayRating.toStringAsFixed(1)
                                  : 'Nouveau',
                              style: const AppTextStyles.style(
                                fontWeight: FontWeight.w800,
                                color: PropertyUiConstants.textDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _InfoTile(label: 'Type', value: property.type),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _InfoTile(
                          label: 'Prix',
                          value: '${property.prix} dt',
                        ),
                      ),
                    ],
                  ),
                  if ((property.address ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _InfoTile(label: 'Adresse', value: property.address!),
                  ],
                  const SizedBox(height: 24),
                  const Text(
                    'Description',
                    style: AppTextStyles.style(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: PropertyUiConstants.textDark,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    property.description,
                    style: const AppTextStyles.style(
                      fontSize: 14,
                      height: 1.7,
                      color: PropertyUiConstants.textGrey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (property.facilities.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    const Text(
                      'Equipements',
                      style: AppTextStyles.style(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: PropertyUiConstants.textDark,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: property.facilities
                          .map((item) => FacilityChip(label: item))
                          .toList(),
                    ),
                  ],
                  if (property.rules.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    const Text(
                      'Regles',
                      style: AppTextStyles.style(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: PropertyUiConstants.textDark,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...property.rules.map(
                      (rule) => Padding(
                        padding: const AppSpacingInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: AppSpacingInsets.only(top: 3),
                              child: Icon(
                                Icons.check_circle_rounded,
                                size: 16,
                                color: PropertyUiConstants.primaryColor,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                rule,
                                style: const AppTextStyles.style(
                                  color: PropertyUiConstants.textGrey,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  _AvailabilityCard(property: property),
                  if (property.latitude != null &&
                      property.longitude != null) ...[
                    const SizedBox(height: 18),
                    _PropertyLocationMapCard(property: property),
                  ],
                  const SizedBox(height: 18),
                  _ReservationJourneyCard(isOwnerSession: _isOwnerSession),
                  const SizedBox(height: 24),
                  _PropertyReviewsSection(
                    logementId: property.logementId,
                    fallbackAverageRating: _displayRating,
                    onRatingChanged: (value) {
                      if (!mounted) return;
                      setState(() {
                        _displayRating = value;
                      });
                    },
                  ),
                  if (!_isOwnListing) ...[
                    const SizedBox(height: 28),
                    _ReservationActionPanel(
                      property: property,
                      onContact: () => _openConversation(context),
                      onReserve: () async {
                        final allowed = await AuthFlow.ensureAuthenticated(
                          context,
                          requestedRoute: '/NavigatorScreen',
                        );
                        if (!allowed) return;
                        if (!context.mounted) return;

                        final created = await showModalBottomSheet<bool>(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: AppColors.white,
                          shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(28),
                            ),
                          ),
                          builder: (_) => _ReservationSheet(property: property),
                        );

                        if (created == true && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Demande envoyée avec succès'),
                            ),
                          );
                        }
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AvailabilityCard extends StatelessWidget {
  const _AvailabilityCard({required this.property});

  final Property property;

  @override
  Widget build(BuildContext context) {
    final isAvailableNow = property.availableNow;
    final accent = isAvailableNow
        ? AppColors.hexFF16A34A
        : PropertyUiConstants.primaryColor;
    final title = isAvailableNow
        ? 'Disponible maintenant'
        : property.availableFrom?.trim().isNotEmpty == true
        ? 'Disponible à partir du ${_formatDate(property.availableFrom!)}'
        : 'Disponibilité à confirmer';

    final subtitle = property.availableTo?.trim().isNotEmpty == true
        ? 'Fin de disponibilité estimée: ${_formatDate(property.availableTo!)}'
        : 'Aucune date de fin renseignée pour le moment.';

    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 44,
            width: 44,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.10),
              borderRadius: AppRadius.circular(14),
            ),
            child: Icon(
              isAvailableNow
                  ? Icons.check_circle_rounded
                  : Icons.schedule_rounded,
              color: accent,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Disponibilité',
                  style: AppTextStyles.style(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: PropertyUiConstants.textDark,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  title,
                  style: AppTextStyles.style(
                    color: accent,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: const AppTextStyles.style(
                    color: PropertyUiConstants.textGrey,
                    fontWeight: FontWeight.w600,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _formatDate(String value) {
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return value;
    return '${parsed.day.toString().padLeft(2, '0')}/${parsed.month.toString().padLeft(2, '0')}/${parsed.year}';
  }
}

class _PropertyLocationMapCard extends StatelessWidget {
  const _PropertyLocationMapCard({required this.property});

  final Property property;

  Future<void> _openExternalMap(BuildContext context) async {
    final latitude = property.latitude;
    final longitude = property.longitude;
    if (latitude == null || longitude == null) {
      return;
    }

    final googleMapsUri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '$latitude,$longitude',
    });

    final launched =
        await _tryLaunchMapUri(googleMapsUri, LaunchMode.externalApplication) ||
        await _tryLaunchMapUri(googleMapsUri, LaunchMode.platformDefault);

    if (launched) {
      return;
    }

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Impossible d’ouvrir Google Maps pour le moment.'),
      ),
    );
  }

  Future<bool> _tryLaunchMapUri(Uri uri, LaunchMode mode) async {
    try {
      return await launchUrl(uri, mode: mode);
    } on Object {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final latitude = property.latitude;
    final longitude = property.longitude;
    if (latitude == null || longitude == null) {
      return const SizedBox.shrink();
    }

    final point = LatLng(latitude, longitude);

    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.all(16),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Localisation',
            style: AppTextStyles.style(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: PropertyUiConstants.textDark,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            (property.address ?? property.lieu).trim(),
            style: const AppTextStyles.style(
              color: PropertyUiConstants.textGrey,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: AppRadius.circular(18),
            child: SizedBox(
              height: 220,
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: point,
                  initialZoom: 13,
                  interactionOptions: const InteractionOptions(
                    flags:
                        InteractiveFlag.drag |
                        InteractiveFlag.pinchZoom |
                        InteractiveFlag.doubleTapZoom,
                  ),
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.example.smartstay',
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: point,
                        width: 82,
                        height: 82,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const AppSpacingInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: PropertyUiConstants.primaryColor,
                                borderRadius: AppRadius.circular(999),
                                boxShadow: [
                                  AppShadows.custom(
                                    color: PropertyUiConstants.primaryColor
                                        .withValues(alpha: 0.26),
                                    blurRadius: 12,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: Text(
                                '${property.prix} dt',
                                style: const AppTextStyles.style(
                                  color: AppColors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              width: 16,
                              height: 16,
                              decoration: BoxDecoration(
                                color: PropertyUiConstants.primaryColor,
                                borderRadius: const BorderRadius.only(
                                  bottomLeft: Radius.circular(4),
                                  bottomRight: Radius.circular(10),
                                  topLeft: Radius.circular(10),
                                  topRight: Radius.circular(10),
                                ),
                              ),
                              transform: Matrix4.rotationZ(0.78),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton.icon(
              onPressed: () => _openExternalMap(context),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.hexFFDCE4F7),
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadius.circular(16),
                ),
              ),
              icon: const Icon(
                Icons.map_rounded,
                color: PropertyUiConstants.primaryColor,
              ),
              label: const Text(
                'Ouvrir dans Google Maps',
                style: AppTextStyles.style(
                  color: PropertyUiConstants.textDark,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReservationJourneyCard extends StatelessWidget {
  const _ReservationJourneyCard({required this.isOwnerSession});

  final bool isOwnerSession;

  @override
  Widget build(BuildContext context) {
    if (isOwnerSession) {
      return const SizedBox.shrink();
    }

    final steps = [
      ('1', 'Choisis', 'Sélectionne une visite ou une période de séjour'),
      ('2', 'Envoie', 'Ajoute un message clair au propriétaire'),
      ('3', 'Réponse', 'Le propriétaire accepte ou refuse depuis son espace'),
    ];

    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.hexFFF8FBFF,
        borderRadius: AppRadius.circular(22),
        border: Border.all(color: AppColors.hexFFDCE7FF),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Comment ça marche',
            style: AppTextStyles.style(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: PropertyUiConstants.textDark,
            ),
          ),
          const SizedBox(height: 12),
          ...steps.map(
            (step) => Padding(
              padding: const AppSpacingInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 30,
                    width: 30,
                    decoration: BoxDecoration(
                      color: PropertyUiConstants.primaryColor,
                      borderRadius: AppRadius.circular(999),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      step.$1,
                      style: const AppTextStyles.style(
                        color: AppColors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          step.$2,
                          style: const AppTextStyles.style(
                            color: PropertyUiConstants.textDark,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          step.$3,
                          style: const AppTextStyles.style(
                            color: PropertyUiConstants.textGrey,
                            fontWeight: FontWeight.w600,
                            height: 1.4,
                          ),
                        ),
                      ],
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
}

class _ReservationActionPanel extends StatelessWidget {
  const _ReservationActionPanel({
    required this.property,
    required this.onContact,
    required this.onReserve,
  });

  final Property property;
  final VoidCallback onContact;
  final Future<void> Function() onReserve;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(24),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          AppShadows.custom(
            color: AppColors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Passer à l’action',
            style: AppTextStyles.style(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: PropertyUiConstants.textDark,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Ce logement est proposé à ${property.prix} dt. Tu peux d’abord contacter le propriétaire, ou envoyer directement une demande de visite ou de réservation.',
            style: const AppTextStyles.style(
              color: PropertyUiConstants.textGrey,
              fontWeight: FontWeight.w600,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onContact,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadius.circular(18),
                    ),
                  ),
                  icon: const Icon(Icons.chat_bubble_outline_rounded),
                  label: const Text('Contacter'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onReserve,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: PropertyUiConstants.primaryColor,
                    minimumSize: const Size.fromHeight(56),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadius.circular(18),
                    ),
                  ),
                  icon: const Icon(
                    Icons.event_available_rounded,
                    color: AppColors.white,
                  ),
                  label: const Text(
                    'Réserver',
                    style: AppTextStyles.style(
                      color: AppColors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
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
}

class _PropertyReviewsSection extends StatefulWidget {
  const _PropertyReviewsSection({
    required this.logementId,
    required this.fallbackAverageRating,
    required this.onRatingChanged,
  });

  final int logementId;
  final double fallbackAverageRating;
  final ValueChanged<double> onRatingChanged;

  @override
  State<_PropertyReviewsSection> createState() =>
      _PropertyReviewsSectionState();
}

class _PropertyReviewsSectionState extends State<_PropertyReviewsSection> {
  final _fetchPropertyReviewsUseCase =
      InjectionContainer.I.property.fetchPropertyReviewsUseCase;
  final _fetchMyPropertyReviewUseCase =
      InjectionContainer.I.property.fetchMyPropertyReviewUseCase;
  final _createPropertyReviewUseCase =
      InjectionContainer.I.property.createPropertyReviewUseCase;
  final _updatePropertyReviewUseCase =
      InjectionContainer.I.property.updatePropertyReviewUseCase;
  final _getSavedSessionUseCase =
      InjectionContainer.I.auth.getSavedSessionUseCase;

  late Future<_PropertyReviewsPayload> _future;
  bool _canReview = false;

  @override
  void initState() {
    super.initState();
    _loadSession();
    _future = _loadData();
  }

  Future<void> _loadSession() async {
    final session = await _getSavedSessionUseCase();
    if (!mounted) return;
    setState(() {
      _canReview = session?.isStudent == true;
    });
  }

  Future<_PropertyReviewsPayload> _loadData() async {
    final reviews = await _fetchPropertyReviewsUseCase(widget.logementId);
    PropertyReview? myReview;
    try {
      myReview = await _fetchMyPropertyReviewUseCase(widget.logementId);
    } catch (_) {
      myReview = null;
    }
    return _PropertyReviewsPayload(reviews: reviews, myReview: myReview);
  }

  Future<void> _openReviewSheet(PropertyReview? existingReview) async {
    int rating = existingReview?.rating ?? 5;
    final commentController = TextEditingController(
      text: existingReview?.comment ?? '',
    );

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: AppSpacingInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Center(
                    child: SizedBox(width: 56, child: Divider(thickness: 4)),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    existingReview == null
                        ? 'Noter ce logement'
                        : 'Modifier mon avis',
                    style: const AppTextStyles.style(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(5, (index) {
                      final star = index + 1;
                      return IconButton(
                        onPressed: () => setModalState(() => rating = star),
                        icon: Icon(
                          star <= rating
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          color: AppColors.amber,
                          size: 34,
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: commentController,
                    maxLines: 4,
                    decoration: InputDecoration(
                      hintText: 'Partage ton expérience dans ce logement...',
                      border: OutlineInputBorder(
                        borderRadius: AppRadius.circular(16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(
                        existingReview == null ? 'Publier' : 'Modifier',
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (confirmed != true) {
      commentController.dispose();
      return;
    }

    try {
      if (existingReview == null) {
        await _createPropertyReviewUseCase(
          logementId: widget.logementId,
          rating: rating,
          comment: commentController.text,
        );
      } else {
        await _updatePropertyReviewUseCase(
          reviewId: existingReview.id,
          rating: rating,
          comment: commentController.text,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existingReview == null
                ? 'Avis envoyé avec succès'
                : 'Avis modifié avec succès',
          ),
        ),
      );
      setState(() {
        _future = _loadData();
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(ErrorFormatter.message(error))));
    } finally {
      commentController.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_PropertyReviewsPayload>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Container(
            width: double.infinity,
            padding: const AppSpacingInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: AppRadius.circular(22),
              boxShadow: [
                AppShadows.custom(
                  color: AppColors.black.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: const Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError) {
          return Container(
            width: double.infinity,
            padding: const AppSpacingInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: AppRadius.circular(22),
              boxShadow: [
                AppShadows.custom(
                  color: AppColors.black.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Avis du logement',
                  style: AppTextStyles.style(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: PropertyUiConstants.textDark,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  ErrorFormatter.message(snapshot.error),
                  style: const AppTextStyles.style(
                    color: PropertyUiConstants.textGrey,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          );
        }

        final payload =
            snapshot.data ??
            const _PropertyReviewsPayload(
              reviews: PropertyReviewCollection(
                totalReviews: 0,
                averageRating: null,
                reviews: [],
              ),
            );
        final myReview = payload.myReview;
        final effectiveReviews = <PropertyReview>[
          ...payload.reviews.reviews,
          if (myReview != null &&
              !payload.reviews.reviews.any(
                (review) => review.id == myReview.id,
              ))
            myReview,
        ];
        final effectiveTotalReviews = effectiveReviews.length;
        final effectiveAverage = effectiveTotalReviews == 0
            ? null
            : effectiveReviews.fold<double>(
                    0,
                    (sum, review) => sum + review.rating,
                  ) /
                  effectiveTotalReviews;
        final average = effectiveAverage ?? widget.fallbackAverageRating;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          widget.onRatingChanged(average > 0 ? average : 0);
        });

        return Container(
          width: double.infinity,
          padding: const AppSpacingInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: AppRadius.circular(22),
            boxShadow: [
              AppShadows.custom(
                color: AppColors.black.withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Avis du logement',
                style: AppTextStyles.style(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: PropertyUiConstants.textDark,
                ),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final isCompact = constraints.maxWidth < 380;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const AppSpacingInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.hexFFFFF7E6,
                          borderRadius: AppRadius.circular(16),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              color: AppColors.hexFFFFB800,
                              size: 20,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              average > 0
                                  ? average.toStringAsFixed(1)
                                  : 'Nouveau',
                              style: const AppTextStyles.style(
                                fontWeight: FontWeight.w800,
                                color: PropertyUiConstants.textDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        effectiveTotalReviews > 0
                            ? '$effectiveTotalReviews avis'
                            : 'Pas encore d’avis',
                        style: const AppTextStyles.style(
                          color: PropertyUiConstants.textGrey,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (_canReview)
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            minWidth: isCompact ? 0 : 118,
                          ),
                          child: OutlinedButton.icon(
                            onPressed: () => _openReviewSheet(myReview),
                            icon: Icon(
                              myReview == null
                                  ? Icons.rate_review_outlined
                                  : Icons.edit_rounded,
                            ),
                            label: Text(
                              myReview == null ? 'Noter' : 'Modifier',
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              if (effectiveReviews.isNotEmpty) ...[
                const SizedBox(height: 16),
                ...effectiveReviews.map(
                  (review) => _PropertyReviewCard(review: review),
                ),
              ] else ...[
                const SizedBox(height: 14),
                const Text(
                  'Aucun commentaire disponible pour le moment.',
                  style: AppTextStyles.style(
                    color: PropertyUiConstants.textGrey,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _PropertyReviewCard extends StatelessWidget {
  const _PropertyReviewCard({required this.review});

  final PropertyReview review;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const AppSpacingInsets.only(bottom: 12),
      padding: const AppSpacingInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.hexFFF8FAFF,
        borderRadius: AppRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  review.authorName,
                  style: const AppTextStyles.style(
                    fontWeight: FontWeight.w800,
                    color: PropertyUiConstants.textDark,
                  ),
                ),
              ),
              Row(
                children: List.generate(5, (index) {
                  return Icon(
                    index < review.rating
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    size: 16,
                    color: AppColors.hexFFFFB800,
                  );
                }),
              ),
            ],
          ),
          if ((review.comment ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              review.comment!,
              style: const AppTextStyles.style(
                color: PropertyUiConstants.textGrey,
                fontWeight: FontWeight.w500,
                height: 1.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PropertyReviewsPayload {
  const _PropertyReviewsPayload({required this.reviews, this.myReview});

  final PropertyReviewCollection reviews;
  final PropertyReview? myReview;
}

class _SheetPill extends StatelessWidget {
  const _SheetPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const AppSpacingInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(999),
      ),
      child: Text(
        label,
        style: const AppTextStyles.style(
          color: PropertyUiConstants.textDark,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(18),
        boxShadow: [
          AppShadows.custom(
            color: AppColors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const AppTextStyles.style(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: PropertyUiConstants.textGrey,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const AppTextStyles.style(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: PropertyUiConstants.textDark,
            ),
          ),
        ],
      ),
    );
  }
}

class _PropertyGallery extends StatefulWidget {
  const _PropertyGallery({required this.imageUrls});

  final List<String> imageUrls;

  @override
  State<_PropertyGallery> createState() => _PropertyGalleryState();
}

class _PropertyGalleryState extends State<_PropertyGallery> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;

  Future<void> _openFullscreenGallery(int initialIndex) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _FullscreenGalleryPage(
          imageUrls: widget.imageUrls,
          initialIndex: initialIndex,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.imageUrls.isEmpty) {
      return Container(
        color: AppColors.hexFFEAF0FF,
        alignment: Alignment.center,
        child: const Icon(
          Icons.home_work_rounded,
          size: 60,
          color: PropertyUiConstants.primaryColor,
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          controller: _pageController,
          itemCount: widget.imageUrls.length,
          onPageChanged: (index) => setState(() => _currentIndex = index),
          itemBuilder: (context, index) {
            return GestureDetector(
              onTap: () => _openFullscreenGallery(index),
              child: Image.network(
                widget.imageUrls[index],
                fit: BoxFit.cover,
                filterQuality: FilterQuality.high,
                gaplessPlayback: true,
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return Container(
                    color: AppColors.hexFFEAF0FF,
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        CircularProgressIndicator(strokeWidth: 2),
                        SizedBox(height: 10),
                        Text(
                          'Chargement de la photo...',
                          style: AppTextStyles.style(
                            color: PropertyUiConstants.textGrey,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  );
                },
                errorBuilder: (_, error, stackTrace) => Container(
                  color: AppColors.hexFFEAF0FF,
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.home_work_rounded,
                    size: 60,
                    color: PropertyUiConstants.primaryColor,
                  ),
                ),
              ),
            );
          },
        ),
        if (widget.imageUrls.length > 1)
          Positioned(
            left: 0,
            right: 0,
            bottom: 18,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const AppSpacingInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.black.withValues(alpha: 0.38),
                    borderRadius: AppRadius.circular(999),
                  ),
                  child: Text(
                    '${_currentIndex + 1}/${widget.imageUrls.length}',
                    style: const AppTextStyles.style(
                      color: AppColors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 52,
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const AppSpacingInsets.symmetric(horizontal: 18),
                    scrollDirection: Axis.horizontal,
                    itemCount: widget.imageUrls.length,
                    separatorBuilder: (_, index) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final selected = index == _currentIndex;
                      return GestureDetector(
                        onTap: () {
                          if (selected) {
                            _openFullscreenGallery(index);
                            return;
                          }
                          _pageController.animateToPage(
                            index,
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOut,
                          );
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: selected ? 62 : 48,
                          decoration: BoxDecoration(
                            borderRadius: AppRadius.circular(14),
                            border: Border.all(
                              color: selected
                                  ? AppColors.white
                                  : AppColors.white.withValues(alpha: 0.65),
                              width: selected ? 2 : 1,
                            ),
                            boxShadow: selected
                                ? [
                                    AppShadows.custom(
                                      color: AppColors.black.withValues(
                                        alpha: 0.18,
                                      ),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ]
                                : null,
                          ),
                          child: ClipRRect(
                            borderRadius: AppRadius.circular(12),
                            child: Image.network(
                              widget.imageUrls[index],
                              fit: BoxFit.cover,
                              filterQuality: FilterQuality.medium,
                              errorBuilder: (_, error, stackTrace) => Container(
                                color: AppColors.white24,
                                alignment: Alignment.center,
                                child: const Icon(
                                  Icons.broken_image_outlined,
                                  color: AppColors.white,
                                  size: 18,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _FullscreenGalleryPage extends StatefulWidget {
  const _FullscreenGalleryPage({
    required this.imageUrls,
    required this.initialIndex,
  });

  final List<String> imageUrls;
  final int initialIndex;

  @override
  State<_FullscreenGalleryPage> createState() => _FullscreenGalleryPageState();
}

class _FullscreenGalleryPageState extends State<_FullscreenGalleryPage> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.black,
      body: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              controller: _pageController,
              itemCount: widget.imageUrls.length,
              onPageChanged: (index) => setState(() => _currentIndex = index),
              itemBuilder: (context, index) {
                return InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: Center(
                    child: Image.network(
                      widget.imageUrls[index],
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                      gaplessPlayback: true,
                      loadingBuilder: (context, child, progress) {
                        if (progress == null) return child;
                        return const Center(
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              AppColors.white,
                            ),
                          ),
                        );
                      },
                      errorBuilder: (_, error, stackTrace) => const Center(
                        child: Icon(
                          Icons.broken_image_outlined,
                          color: AppColors.white70,
                          size: 40,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            Positioned(
              top: 12,
              left: 12,
              child: Material(
                color: AppColors.white.withValues(alpha: 0.14),
                borderRadius: AppRadius.circular(14),
                child: InkWell(
                  borderRadius: AppRadius.circular(14),
                  onTap: () => Navigator.of(context).pop(),
                  child: const Padding(
                    padding: AppSpacingInsets.all(10),
                    child: Icon(
                      Icons.close_rounded,
                      color: AppColors.white,
                      size: 22,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 14,
              right: 14,
              child: Container(
                padding: const AppSpacingInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.white.withValues(alpha: 0.14),
                  borderRadius: AppRadius.circular(999),
                ),
                child: Text(
                  '${_currentIndex + 1}/${widget.imageUrls.length}',
                  style: const AppTextStyles.style(
                    color: AppColors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            if (widget.imageUrls.length > 1)
              Positioned(
                left: 0,
                right: 0,
                bottom: 20,
                child: SizedBox(
                  height: 62,
                  child: ListView.separated(
                    padding: const AppSpacingInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: widget.imageUrls.length,
                    separatorBuilder: (_, index) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      final selected = index == _currentIndex;
                      return GestureDetector(
                        onTap: () {
                          _pageController.animateToPage(
                            index,
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOut,
                          );
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: selected ? 72 : 56,
                          decoration: BoxDecoration(
                            borderRadius: AppRadius.circular(14),
                            border: Border.all(
                              color: selected
                                  ? AppColors.white
                                  : AppColors.white54,
                              width: selected ? 2 : 1,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: AppRadius.circular(12),
                            child: Image.network(
                              widget.imageUrls[index],
                              fit: BoxFit.cover,
                              filterQuality: FilterQuality.medium,
                              errorBuilder: (_, error, stackTrace) => Container(
                                color: AppColors.white10,
                                alignment: Alignment.center,
                                child: const Icon(
                                  Icons.broken_image_outlined,
                                  color: AppColors.white70,
                                  size: 18,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ReservationSheet extends StatefulWidget {
  const _ReservationSheet({required this.property});

  final Property property;

  @override
  State<_ReservationSheet> createState() => _ReservationSheetState();
}

class _ReservationSheetState extends State<_ReservationSheet> {
  final _createReservationUseCase =
      InjectionContainer.I.reservations.createReservationUseCase;
  final TextEditingController _messageController = TextEditingController();

  String _type = 'visit';
  DateTime? _visitDate;
  String? _visitTime;
  DateTime? _startDate;
  DateTime? _endDate;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({
    required DateTime? initialDate,
    required ValueChanged<DateTime> onPicked,
  }) async {
    final now = DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: DateTime(now.year + 2),
      initialDate: initialDate ?? now,
    );

    if (pickedDate == null || !mounted) return;
    onPicked(pickedDate);
  }

  Future<void> _submit() async {
    final allowed = await AuthFlow.ensureAuthenticated(
      context,
      requestedRoute: '/NavigatorScreen',
    );
    if (!allowed) return;

    if (_type == 'visit' && _visitDate == null) {
      _showMessage('Choisis une date de visite');
      return;
    }
    if (_type == 'visit' && (_visitTime == null || _visitTime!.isEmpty)) {
      _showMessage('Choisis un créneau horaire');
      return;
    }
    if (_type == 'visit') {
      final totalMinutes = _timeToMinutes(_visitTime!);
      final window = _visitWindowMinutes;
      if (totalMinutes == null ||
          totalMinutes < window.$1 ||
          totalMinutes > window.$2) {
        _showMessage(
          'Heure invalide: choisis une heure entre ${_minutesToTimeText(window.$1)} et ${_minutesToTimeText(window.$2)}',
        );
        return;
      }
      final confirmed = await _confirmVisitSummary();
      if (confirmed != true) {
        return;
      }
    }

    if (_type == 'booking' && (_startDate == null || _endDate == null)) {
      _showMessage('Choisis les dates de début et de fin');
      return;
    }

    if (_type == 'booking' && _startDate!.isAfter(_endDate!)) {
      _showMessage('La date de début doit précéder la date de fin');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      if (_type == 'visit') {
        final selectedMinutes = _timeToMinutes(_visitTime!);
        final preference = _deriveVisitPreference(selectedMinutes);
        final suggestion = await _createReservationUseCase.availableVisitSlots(
          logementId: widget.property.logementId,
          visitDate: _visitDate!,
          preference: preference,
        );
        if (suggestion.availableSlots.isEmpty) {
          throw Exception(
            'Aucun créneau disponible pour cette date. Choisis une autre date.',
          );
        }
        if (!suggestion.availableSlots.contains(_visitTime)) {
          final fallbackTime =
              suggestion.recommendedSlot ?? suggestion.availableSlots.first;
          _visitTime = fallbackTime;
        }
        await _createReservationUseCase.visit(
          logementId: widget.property.logementId,
          visitDate: _visitDate!,
          visitTime: _visitTime!,
          message: _messageController.text,
        );
      } else {
        await _createReservationUseCase.booking(
          logementId: widget.property.logementId,
          startDate: _formatDate(_startDate!),
          endDate: _formatDate(_endDate!),
          message: _messageController.text,
        );
      }

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      if (AuthFlow.isSessionExpiredError(error)) {
        await AuthFlow.logoutAndRedirectToLogin(
          context,
          message: 'Session expirée. Reconnecte-toi pour continuer.',
        );
        return;
      }
      _showMessage(ErrorFormatter.message(error));
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _showMessage(String message) {
    final rootContext = Navigator.of(context, rootNavigator: true).context;
    final messenger = ScaffoldMessenger.maybeOf(rootContext);
    if (messenger != null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
      return;
    }

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Erreur'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  int? get _bookingDurationInDays {
    if (_startDate == null || _endDate == null) {
      return null;
    }

    final start = DateTime(
      _startDate!.year,
      _startDate!.month,
      _startDate!.day,
    );
    final end = DateTime(_endDate!.year, _endDate!.month, _endDate!.day);
    return end.difference(start).inDays + 1;
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  String _labelDate(DateTime? date, {bool includeTime = false}) {
    if (date == null) {
      return 'Choisir une date';
    }

    final base =
        '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
    if (!includeTime) {
      return base;
    }

    final time =
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    return '$base à $time';
  }

  Future<bool?> _confirmVisitSummary() {
    final selectedTime = _visitTime ?? '--:--';
    final selectedDate = _labelDate(_visitDate);
    final message = _messageController.text.trim();

    return showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Résumé de ta demande'),
          content: SizedBox(
            width: 460,
            child: Container(
              padding: const AppSpacingInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.hexFFF8FAFC,
                borderRadius: AppRadius.circular(16),
                border: Border.all(color: AppColors.hexFFE5E7EB),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _summaryLine('Logement', widget.property.nom),
                  _summaryLine('Ville', widget.property.lieu),
                  _summaryLine('Date', selectedDate),
                  _summaryLine('Heure', selectedTime),
                  _summaryLine(
                    'Message',
                    message.isEmpty ? 'Aucun message' : message,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Modifier'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Confirmer la demande'),
            ),
          ],
        );
      },
    );
  }

  Widget _summaryLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 78,
            child: Text(
              '$label :',
              style: const AppTextStyles.style(
                fontWeight: FontWeight.w700,
                color: PropertyUiConstants.textDark,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const AppTextStyles.style(
                color: PropertyUiConstants.textGrey,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool _isSameDate(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  bool _isSlotDisabled(String slot) {
    if (!widget.property.visitAvailabilityEnabled) {
      return true;
    }

    if (_visitDate == null) {
      return false;
    }

    final now = DateTime.now();
    if (!_isSameDate(_visitDate!, now)) {
      return false;
    }

    final slotMinutes = _timeToMinutes(slot);
    if (slotMinutes == null) {
      return true;
    }

    final nowMinutes = (now.hour * 60) + now.minute;
    return slotMinutes <= nowMinutes;
  }

  int? _timeToMinutes(String value) {
    final match = RegExp(
      r'^([01]?\d|2[0-3]):([0-5]\d)$',
    ).firstMatch(value.trim());
    if (match == null) return null;
    return int.parse(match.group(1)!) * 60 + int.parse(match.group(2)!);
  }

  String _minutesToTimeText(int totalMinutes) {
    final hours = (totalMinutes ~/ 60).toString().padLeft(2, '0');
    final minutes = (totalMinutes % 60).toString().padLeft(2, '0');
    return '$hours:$minutes';
  }

  bool get _isVisitTimeOutOfRange {
    final selected = _visitTime;
    if (selected == null || selected.isEmpty) return false;
    final total = _timeToMinutes(selected);
    if (total == null) return true;
    final window = _visitWindowMinutes;
    return total < window.$1 || total > window.$2;
  }

  int _defaultVisitTimeMinutes() {
    final now = DateTime.now();
    var total = (now.hour * 60) + now.minute;
    final window = _visitWindowMinutes;
    if (total < window.$1) total = window.$1;
    if (total > window.$2) total = window.$2;
    return total;
  }

  (int, int) get _visitWindowMinutes {
    final start = _timeToMinutes(widget.property.visitAvailabilityStartTime);
    final end = _timeToMinutes(widget.property.visitAvailabilityEndTime);
    final min = start ?? 8 * 60;
    final max = end ?? 20 * 60;
    if (max < min) return (8 * 60, 20 * 60);
    return (min, max);
  }

  String _deriveVisitPreference(int? totalMinutes) {
    if (totalMinutes == null) return 'matin';
    if (totalMinutes < 12 * 60) return 'matin';
    if (totalMinutes < 17 * 60) return 'apres-midi';
    return 'soir';
  }

  Future<void> _pickPreciseVisitTime() async {
    final initialMinutes =
        _timeToMinutes(_visitTime ?? '') ?? _defaultVisitTimeMinutes();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: initialMinutes ~/ 60,
        minute: initialMinutes % 60,
      ),
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(alwaysUse24HourFormat: true),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
    if (picked == null || !mounted) return;

    final totalMinutes = (picked.hour * 60) + picked.minute;
    final window = _visitWindowMinutes;
    setState(() {
      _visitTime = _minutesToTimeText(totalMinutes);
    });
    if (totalMinutes < window.$1 || totalMinutes > window.$2) {
      _showMessage(
        'Heure invalide: choisis une heure entre ${_minutesToTimeText(window.$1)} et ${_minutesToTimeText(window.$2)}',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: AppSpacingInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Center(
              child: SizedBox(width: 56, child: Divider(thickness: 4)),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const AppSpacingInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.hexFFEAF1FF, AppColors.hexFFF8FBFF],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: AppRadius.circular(22),
                border: Border.all(color: AppColors.hexFFD9E5FF),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Envoyer une demande',
                    style: AppTextStyles.style(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: PropertyUiConstants.primaryColor,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.property.nom,
                    style: const AppTextStyles.style(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: PropertyUiConstants.textDark,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _ReservationInfoPill(
                        icon: Icons.location_on_outlined,
                        label: widget.property.lieu,
                      ),
                      _ReservationInfoPill(
                        icon: Icons.payments_outlined,
                        label: '${widget.property.prix} dt / mois',
                      ),
                      _ReservationInfoPill(
                        icon: Icons.home_work_outlined,
                        label: widget.property.type,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'visit', label: Text('Visite')),
                ButtonSegment(value: 'booking', label: Text('Réservation')),
              ],
              selected: {_type},
              onSelectionChanged: (selection) {
                setState(() => _type = selection.first);
              },
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const AppSpacingInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.hexFFF8FAFC,
                borderRadius: AppRadius.circular(18),
                border: Border.all(color: AppColors.hexFFE5E7EB),
              ),
              child: Text(
                _type == 'visit'
                    ? 'Sélectionne un créneau disponible pour visiter ce logement.'
                    : 'Indique tes dates souhaitées de séjour. Le propriétaire pourra accepter ou refuser ta demande.',
                style: const AppTextStyles.style(
                  color: PropertyUiConstants.textGrey,
                  fontWeight: FontWeight.w600,
                  height: 1.45,
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_type == 'visit')
              _ReservationFieldCard(
                title: 'Date de visite',
                value: _labelDate(_visitDate),
                icon: Icons.calendar_today_rounded,
                onTap: () => _pickDate(
                  initialDate: _visitDate,
                  onPicked: (value) {
                    setState(() {
                      _visitDate = value;
                      if (_visitTime != null && _isSlotDisabled(_visitTime!)) {
                        _visitTime = null;
                      }
                    });
                  },
                ),
              ),
            if (_type == 'visit') ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const AppSpacingInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: AppRadius.circular(18),
                  border: Border.all(color: AppColors.hexFFE5E7EB),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.access_time_filled_rounded,
                          size: 18,
                          color: PropertyUiConstants.primaryColor,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Choisir un horaire disponible',
                          style: AppTextStyles.style(
                            fontWeight: FontWeight.w700,
                            color: PropertyUiConstants.textDark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Choisis une heure de visite entre ${_minutesToTimeText(_visitWindowMinutes.$1)} et ${_minutesToTimeText(_visitWindowMinutes.$2)}',
                      style: const AppTextStyles.style(
                        color: PropertyUiConstants.textGrey,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const SizedBox(height: 2),
                    if (!widget.property.visitAvailabilityEnabled)
                      Container(
                        width: double.infinity,
                        padding: const AppSpacingInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.hexFFF8FAFC,
                          borderRadius: AppRadius.circular(14),
                          border: Border.all(color: AppColors.hexFFE5E7EB),
                        ),
                        child: const Text(
                          'Les visites sont temporairement indisponibles pour ce logement.',
                          style: AppTextStyles.style(
                            color: PropertyUiConstants.textGrey,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    else
                      Container(
                        width: double.infinity,
                        padding: const AppSpacingInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.hexFFF8FAFC,
                          borderRadius: AppRadius.circular(14),
                          border: Border.all(color: AppColors.hexFFE5E7EB),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Choisis une heure précise entre ${_minutesToTimeText(_visitWindowMinutes.$1)} et ${_minutesToTimeText(_visitWindowMinutes.$2)}',
                              style: const AppTextStyles.style(
                                color: PropertyUiConstants.textGrey,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: _pickPreciseVisitTime,
                              icon: const Icon(Icons.schedule_rounded),
                              label: Text(
                                _visitTime == null
                                    ? 'Sélectionner l’heure'
                                    : 'Heure choisie: $_visitTime',
                              ),
                            ),
                            if (_isVisitTimeOutOfRange) ...[
                              const SizedBox(height: 8),
                              const Text(
                                'Heure invalide: choisis une heure entre 08:00 et 20:00.',
                                style: AppTextStyles.style(
                                  color: AppColors.error,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
            if (_type == 'booking') ...[
              _ReservationFieldCard(
                title: 'Début de séjour',
                value: _labelDate(_startDate),
                icon: Icons.event_rounded,
                onTap: () => _pickDate(
                  initialDate: _startDate,
                  onPicked: (value) => setState(() => _startDate = value),
                ),
              ),
              const SizedBox(height: 10),
              _ReservationFieldCard(
                title: 'Fin de séjour',
                value: _labelDate(_endDate),
                icon: Icons.event_available_rounded,
                onTap: () => _pickDate(
                  initialDate: _endDate,
                  onPicked: (value) => setState(() => _endDate = value),
                ),
              ),
              if (_bookingDurationInDays != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const AppSpacingInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.hexFFF1F5FF,
                    borderRadius: AppRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.timelapse_rounded,
                        color: PropertyUiConstants.primaryColor,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Durée estimée: $_bookingDurationInDays jour(s)',
                        style: const AppTextStyles.style(
                          color: PropertyUiConstants.textDark,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: AppRadius.circular(18),
                border: Border.all(color: AppColors.hexFFE5E7EB),
              ),
              child: TextField(
                controller: _messageController,
                maxLines: 5,
                decoration: InputDecoration(
                  hintText: _type == 'visit'
                      ? 'Présente-toi et propose le contexte de ta visite...'
                      : 'Présente ton besoin, ta durée souhaitée et les infos utiles pour le propriétaire...',
                  border: InputBorder.none,
                  contentPadding: const AppSpacingInsets.all(16),
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _isSubmitting ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: PropertyUiConstants.primaryColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadius.circular(18),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _isSubmitting
                          ? Icons.hourglass_top_rounded
                          : Icons.send_rounded,
                      color: AppColors.white,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      _isSubmitting
                          ? 'Envoi en cours...'
                          : _type == 'visit'
                          ? 'Demander une visite'
                          : 'Envoyer la demande de réservation',
                      style: const AppTextStyles.style(
                        color: AppColors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _type == 'visit'
                  ? 'Demande de visite envoyée ✅ Le propriétaire pourra accepter ou refuser.'
                  : 'Le propriétaire recevra ta demande et pourra répondre depuis son espace réservation.',
              style: AppTextStyles.style(
                color: PropertyUiConstants.textGrey,
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReservationFieldCard extends StatelessWidget {
  const _ReservationFieldCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: AppRadius.circular(18),
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const AppSpacingInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: AppRadius.circular(18),
          border: Border.all(color: AppColors.hexFFE5E7EB),
        ),
        child: Row(
          children: [
            Container(
              height: 40,
              width: 40,
              decoration: BoxDecoration(
                color: AppColors.hexFFF1F5FF,
                borderRadius: AppRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: PropertyUiConstants.primaryColor,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const AppTextStyles.style(
                      fontWeight: FontWeight.w800,
                      color: PropertyUiConstants.textDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: const AppTextStyles.style(
                      color: PropertyUiConstants.textGrey,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: PropertyUiConstants.textGrey,
            ),
          ],
        ),
      ),
    );
  }
}

class _ReservationInfoPill extends StatelessWidget {
  const _ReservationInfoPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const AppSpacingInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: PropertyUiConstants.primaryColor),
          const SizedBox(width: 6),
          Text(
            label,
            style: const AppTextStyles.style(
              color: PropertyUiConstants.textDark,
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }
}
