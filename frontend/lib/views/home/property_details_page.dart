import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/utils/error_formatter.dart';
import 'package:smartstay/model/auth%202/data/repositories/api_auth_repository.dart';
import 'package:smartstay/views/chat/api_chat_repository.dart';
import 'package:smartstay/views/chat/message_page.dart';
import 'package:smartstay/views/home/api_property_repository.dart';
import 'package:smartstay/views/home/property.dart';
import 'package:smartstay/views/reservations/api_reservation_repository.dart';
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
  final ApiAuthRepository _authRepository = ApiAuthRepository();
  late double _displayRating;
  bool _isOwnerSession = false;

  @override
  void initState() {
    super.initState();
    _displayRating = widget.property.note;
    _loadSession();
  }

  Future<void> _loadSession() async {
    final session = await _authRepository.getSavedSession();
    if (!mounted) return;
    setState(() {
      _isOwnerSession = session?.isOwner == true;
    });
  }

  Future<void> _openConversation(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final messageController = TextEditingController();
    final chatRepository = ApiChatRepository();

    final initialMessage = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(sheetContext).viewInsets.bottom + 20,
          ),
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
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFE9F0FF), Color(0xFFF8FBFF)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFFDDE7FF)),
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
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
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
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                widget.property.nom,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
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
                      style: TextStyle(height: 1.6),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _SheetPill(label: widget.property.lieu),
                        _SheetPill(label: '${widget.property.prix} dt / mois'),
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
                  fillColor: const Color(0xFFF9FBFF),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: Color(0xFFE1E8F7)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: Color(0xFFE1E8F7)),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(sheetContext).pop(messageController.text.trim());
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: PropertyUiConstants.primaryColor,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.send_rounded, color: Colors.white, size: 18),
                      SizedBox(width: 8),
                      Text(
                        'Envoyer la demande',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );

    messageController.dispose();
    if (initialMessage == null || initialMessage.trim().isEmpty) {
      return;
    }

    try {
      final conversation = await chatRepository.createOrGetConversation(
        logementId: widget.property.logementId,
        initialMessage: initialMessage,
      );

      if (!context.mounted) return;
      if (conversation.isPending) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Demande envoyée. Le propriétaire doit maintenant répondre.'),
          ),
        );
      }
      await navigator.push(
        MaterialPageRoute(
          builder: (_) => ChatConversationPage(chat: conversation),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(ErrorFormatter.message(error)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final property = widget.property;
    final gallery = property.imageUrls.isNotEmpty
        ? property.imageUrls
        : (property.imageUrl.isNotEmpty ? [property.imageUrl] : const <String>[]);

    return Scaffold(
      backgroundColor: PropertyUiConstants.bgColor,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 320,
            pinned: true,
            backgroundColor: Colors.white,
            leading: Padding(
              padding: const EdgeInsets.all(8),
              child: Material(
                color: Colors.white.withOpacity(0.92),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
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
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 30),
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
                              style: const TextStyle(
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
                                    style: const TextStyle(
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
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: PropertyUiConstants.textGrey,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F4FF),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              size: 18,
                              color: Color(0xFFFFB800),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _displayRating > 0
                                  ? _displayRating.toStringAsFixed(1)
                                  : 'Nouveau',
                              style: const TextStyle(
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
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: PropertyUiConstants.textDark,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    property.description,
                    style: const TextStyle(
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
                      style: TextStyle(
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
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: PropertyUiConstants.textDark,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...property.rules.map(
                      (rule) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 3),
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
                                style: const TextStyle(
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
                  if (property.latitude != null && property.longitude != null) ...[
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
                  if (!_isOwnerSession) ...[
                    const SizedBox(height: 28),
                    _ReservationActionPanel(
                      property: property,
                      onContact: () => _openConversation(context),
                      onReserve: () async {
                        final created = await showModalBottomSheet<bool>(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.white,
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
        ? const Color(0xFF16A34A)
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 44,
            width: 44,
            decoration: BoxDecoration(
              color: accent.withOpacity(0.10),
              borderRadius: BorderRadius.circular(14),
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
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: PropertyUiConstants.textDark,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  title,
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: const TextStyle(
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

    final label = Uri.encodeComponent(property.nom);
    final googleMapsUri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude&query_place_id=$label',
    );

    if (await canLaunchUrl(googleMapsUri)) {
      await launchUrl(googleMapsUri, mode: LaunchMode.externalApplication);
      return;
    }

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Impossible d’ouvrir Google Maps pour le moment.'),
      ),
    );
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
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
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: PropertyUiConstants.textDark,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            (property.address ?? property.lieu).trim(),
            style: const TextStyle(
              color: PropertyUiConstants.textGrey,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              height: 220,
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: point,
                  initialZoom: 13,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.drag |
                        InteractiveFlag.pinchZoom |
                        InteractiveFlag.doubleTapZoom,
                  ),
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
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
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: PropertyUiConstants.primaryColor,
                                borderRadius: BorderRadius.circular(999),
                                boxShadow: [
                                  BoxShadow(
                                    color: PropertyUiConstants.primaryColor.withOpacity(0.26),
                                    blurRadius: 12,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: Text(
                                '${property.prix} dt',
                                style: const TextStyle(
                                  color: Colors.white,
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
                side: const BorderSide(color: Color(0xFFDCE4F7)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: const Icon(
                Icons.map_rounded,
                color: PropertyUiConstants.primaryColor,
              ),
              label: const Text(
                'Ouvrir dans Google Maps',
                style: TextStyle(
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FBFF),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFDCE7FF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Comment ça marche',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: PropertyUiConstants.textDark,
            ),
          ),
          const SizedBox(height: 12),
          ...steps.map(
            (step) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 30,
                    width: 30,
                    decoration: BoxDecoration(
                      color: PropertyUiConstants.primaryColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      step.$1,
                      style: const TextStyle(
                        color: Colors.white,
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
                          style: const TextStyle(
                            color: PropertyUiConstants.textDark,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          step.$3,
                          style: const TextStyle(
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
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
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: PropertyUiConstants.textDark,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Ce logement est proposé à ${property.prix} dt. Tu peux d’abord contacter le propriétaire, ou envoyer directement une demande de visite ou de réservation.',
            style: const TextStyle(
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
                      borderRadius: BorderRadius.circular(18),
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
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  icon: const Icon(Icons.event_available_rounded, color: Colors.white),
                  label: const Text(
                    'Réserver',
                    style: TextStyle(
                      color: Colors.white,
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
  State<_PropertyReviewsSection> createState() => _PropertyReviewsSectionState();
}

class _PropertyReviewsSectionState extends State<_PropertyReviewsSection> {
  final ApiPropertyRepository _repository = ApiPropertyRepository();
  final ApiAuthRepository _authRepository = ApiAuthRepository();

  late Future<_PropertyReviewsPayload> _future;
  bool _canReview = false;

  @override
  void initState() {
    super.initState();
    _loadSession();
    _future = _loadData();
  }

  Future<void> _loadSession() async {
    final session = await _authRepository.getSavedSession();
    if (!mounted) return;
    setState(() {
      _canReview = session?.isStudent == true;
    });
  }

  Future<_PropertyReviewsPayload> _loadData() async {
    final reviews = await _repository.fetchPropertyReviews(widget.logementId);
    PropertyReview? myReview;
    try {
      myReview = await _repository.fetchMyPropertyReview(widget.logementId);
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
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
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
                    style: const TextStyle(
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
                          color: Colors.amber,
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
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(existingReview == null ? 'Publier' : 'Modifier'),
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
        await _repository.createPropertyReview(
          logementId: widget.logementId,
          rating: rating,
          comment: commentController.text,
        );
      } else {
        await _repository.updateReview(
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ErrorFormatter.message(error))),
      );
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
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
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
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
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
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: PropertyUiConstants.textDark,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  ErrorFormatter.message(snapshot.error),
                  style: const TextStyle(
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
              !payload.reviews.reviews.any((review) => review.id == myReview.id))
            myReview,
        ];
        final effectiveTotalReviews = effectiveReviews.length;
        final effectiveAverage = effectiveTotalReviews == 0
            ? null
            : effectiveReviews
                    .fold<double>(0, (sum, review) => sum + review.rating) /
                effectiveTotalReviews;
        final average = effectiveAverage ?? widget.fallbackAverageRating;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          widget.onRatingChanged(average > 0 ? average : 0);
        });

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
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
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: PropertyUiConstants.textDark,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF7E6),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          color: Color(0xFFFFB800),
                          size: 20,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          average > 0 ? average.toStringAsFixed(1) : 'Nouveau',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: PropertyUiConstants.textDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    effectiveTotalReviews > 0
                        ? '$effectiveTotalReviews avis'
                        : 'Pas encore d’avis',
                    style: const TextStyle(
                      color: PropertyUiConstants.textGrey,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  if (_canReview)
                    OutlinedButton.icon(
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
                ],
              ),
              if (effectiveReviews.isNotEmpty) ...[
                const SizedBox(height: 16),
                ...effectiveReviews.map((review) => _PropertyReviewCard(review: review)),
              ] else ...[
                const SizedBox(height: 14),
                const Text(
                  'Aucun commentaire disponible pour le moment.',
                  style: TextStyle(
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
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFF),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  review.authorName,
                  style: const TextStyle(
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
                    color: const Color(0xFFFFB800),
                  );
                }),
              ),
            ],
          ),
          if ((review.comment ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              review.comment!,
              style: const TextStyle(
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
  const _PropertyReviewsPayload({
    required this.reviews,
    this.myReview,
  });

  final PropertyReviewCollection reviews;
  final PropertyReview? myReview;
}

class _SheetPill extends StatelessWidget {
  const _SheetPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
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
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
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
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: PropertyUiConstants.textGrey,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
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
        color: const Color(0xFFEAF0FF),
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
                    color: const Color(0xFFEAF0FF),
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        CircularProgressIndicator(strokeWidth: 2),
                        SizedBox(height: 10),
                        Text(
                          'Chargement de la photo...',
                          style: TextStyle(
                            color: PropertyUiConstants.textGrey,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  );
                },
                errorBuilder: (_, __, ___) => Container(
                  color: const Color(0xFFEAF0FF),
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.38),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${_currentIndex + 1}/${widget.imageUrls.length}',
                    style: const TextStyle(
                      color: Colors.white,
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
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    scrollDirection: Axis.horizontal,
                    itemCount: widget.imageUrls.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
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
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selected
                                  ? Colors.white
                                  : Colors.white.withOpacity(0.65),
                              width: selected ? 2 : 1,
                            ),
                            boxShadow: selected
                                ? [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.18),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ]
                                : null,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(
                              widget.imageUrls[index],
                              fit: BoxFit.cover,
                              filterQuality: FilterQuality.medium,
                              errorBuilder: (_, __, ___) => Container(
                                color: Colors.white24,
                                alignment: Alignment.center,
                                child: const Icon(
                                  Icons.broken_image_outlined,
                                  color: Colors.white,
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
      backgroundColor: Colors.black,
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
                              Colors.white,
                            ),
                          ),
                        );
                      },
                      errorBuilder: (_, __, ___) => const Center(
                        child: Icon(
                          Icons.broken_image_outlined,
                          color: Colors.white70,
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
                color: Colors.white.withOpacity(0.14),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => Navigator.of(context).pop(),
                  child: const Padding(
                    padding: EdgeInsets.all(10),
                    child: Icon(
                      Icons.close_rounded,
                      color: Colors.white,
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${_currentIndex + 1}/${widget.imageUrls.length}',
                  style: const TextStyle(
                    color: Colors.white,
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
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: widget.imageUrls.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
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
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selected ? Colors.white : Colors.white54,
                              width: selected ? 2 : 1,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(
                              widget.imageUrls[index],
                              fit: BoxFit.cover,
                              filterQuality: FilterQuality.medium,
                              errorBuilder: (_, __, ___) => Container(
                                color: Colors.white10,
                                alignment: Alignment.center,
                                child: const Icon(
                                  Icons.broken_image_outlined,
                                  color: Colors.white70,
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
  final ApiReservationRepository _reservationRepository =
      ApiReservationRepository();
  final TextEditingController _messageController = TextEditingController();

  String _type = 'visit';
  DateTime? _visitDate;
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
    bool includeTime = false,
  }) async {
    final now = DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: DateTime(now.year + 2),
      initialDate: initialDate ?? now,
    );

    if (pickedDate == null || !mounted) return;

    if (!includeTime) {
      onPicked(pickedDate);
      return;
    }

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );

    if (pickedTime == null) return;

    onPicked(
      DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime.hour,
        pickedTime.minute,
      ),
    );
  }

  Future<void> _submit() async {
    if (_type == 'visit' && _visitDate == null) {
      _showMessage('Choisis une date de visite');
      return;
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
        await _reservationRepository.createVisitReservation(
          logementId: widget.property.logementId,
          visitDate: _visitDate!,
          message: _messageController.text,
        );
      } else {
        await _reservationRepository.createBookingReservation(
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
      _showMessage(ErrorFormatter.message(error));
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  int? get _bookingDurationInDays {
    if (_startDate == null || _endDate == null) {
      return null;
    }

    final start = DateTime(_startDate!.year, _startDate!.month, _startDate!.day);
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

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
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
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFEAF1FF), Color(0xFFF8FBFF)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0xFFD9E5FF)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Envoyer une demande',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: PropertyUiConstants.primaryColor,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.property.nom,
                    style: const TextStyle(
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
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              child: Text(
                _type == 'visit'
                    ? 'Choisis un créneau de visite et ajoute un court message pour te présenter au propriétaire.'
                    : 'Indique tes dates souhaitées de séjour. Le propriétaire pourra accepter ou refuser ta demande.',
                style: const TextStyle(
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
                value: _labelDate(_visitDate, includeTime: true),
                icon: Icons.calendar_today_rounded,
                onTap: () => _pickDate(
                  initialDate: _visitDate,
                  includeTime: true,
                  onPicked: (value) => setState(() => _visitDate = value),
                ),
              ),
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
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5FF),
                    borderRadius: BorderRadius.circular(16),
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
                        style: const TextStyle(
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
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              child: TextField(
                controller: _messageController,
                maxLines: 5,
                decoration: InputDecoration(
                  hintText: _type == 'visit'
                      ? 'Présente-toi et propose le contexte de ta visite...'
                      : 'Présente ton besoin, ta durée souhaitée et les infos utiles pour le propriétaire...',
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.all(16),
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
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _isSubmitting
                          ? Icons.hourglass_top_rounded
                          : Icons.send_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      _isSubmitting
                          ? 'Envoi en cours...'
                          : _type == 'visit'
                          ? 'Envoyer la demande de visite'
                          : 'Envoyer la demande de réservation',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Le propriétaire recevra ta demande et pourra répondre depuis son espace réservation.',
              style: TextStyle(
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
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Row(
          children: [
            Container(
              height: 40,
              width: 40,
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5FF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: PropertyUiConstants.primaryColor, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: PropertyUiConstants.textDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: const TextStyle(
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
  const _ReservationInfoPill({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: PropertyUiConstants.primaryColor),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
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
