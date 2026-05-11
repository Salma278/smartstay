import 'package:flutter/material.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/utils/auth_flow.dart';
import 'package:smartstay/model/auth/domain/entities/auth_session.dart';
import 'package:smartstay/model/reservations/domain/entities/reservation_item.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_color.dart';

class ReservationsPage extends StatefulWidget {
  const ReservationsPage({super.key});

  @override
  State<ReservationsPage> createState() => _ReservationsPageState();
}

class _ReservationsPageState extends State<ReservationsPage> {
  final _fetchReservationsUseCase =
      InjectionContainer.I.reservations.fetchReservationsUseCase;
  final _manageReservationUseCase =
      InjectionContainer.I.reservations.manageReservationUseCase;
  final _getSavedSessionUseCase =
      InjectionContainer.I.auth.getSavedSessionUseCase;

  bool _isLoading = true;
  String? _errorMessage;
  AuthSession? _session;
  List<ReservationItem> _reservations = const [];
  String _statusFilter = 'all';
  int? _paymentReservationId;

  bool get _isOwner => _session?.isOwner == true;

  int get _pendingCount =>
      _reservations.where((item) => item.status == 'pending').length;
  int get _acceptedCount =>
      _reservations.where((item) => item.status == 'accepted').length;
  int get _historyCount => _reservations
      .where(
        (item) => ['completed', 'cancelled', 'rejected'].contains(item.status),
      )
      .length;

  List<ReservationItem> get _filteredReservations {
    final items = _reservations.where((reservation) {
      switch (_statusFilter) {
        case 'pending':
          return reservation.status == 'pending';
        case 'confirmed':
          return reservation.status == 'accepted';
        case 'history':
          return [
            'completed',
            'cancelled',
            'rejected',
          ].contains(reservation.status);
        default:
          return true;
      }
    }).toList();

    items.sort((a, b) {
      final aDate = a.requestedDate ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bDate = b.requestedDate ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bDate.compareTo(aDate);
    });

    return items;
  }

  @override
  void initState() {
    super.initState();
    _loadReservations();
  }

  Future<void> _loadReservations() async {
    final allowed = await AuthFlow.ensureAuthenticated(
      context,
      requestedRoute: '/reservations',
    );
    if (!allowed) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final session = await _getSavedSessionUseCase();
      if (session == null) {
        throw Exception('Session expirée. Reconnecte-toi pour continuer.');
      }

      final data = session.isOwner
          ? await _fetchReservationsUseCase.ownerReservations()
          : await _fetchReservationsUseCase.myReservations();

      if (!mounted) return;
      setState(() {
        _session = session;
        _reservations = data;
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
      setState(() {
        _errorMessage = error.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _cancelReservation(ReservationItem reservation) async {
    final confirmed = await _confirmAction(
      title: 'Annuler la réservation',
      message:
          'Cette demande sera annulée et le propriétaire sera informé. Continuer ?',
      confirmLabel: 'Annuler la demande',
      destructive: true,
    );

    if (confirmed != true) {
      return;
    }

    try {
      await _manageReservationUseCase.cancel(reservation.id);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Réservation annulée')));
      await _loadReservations();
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_prettyError(error))));
    }
  }

  Future<void> _respondToReservation(
    ReservationItem reservation, {
    required String action,
  }) async {
    String? ownerMessage;
    if (action == 'reject' || action == 'cancel') {
      ownerMessage = await _promptOwnerMessage(
        title: action == 'reject'
            ? 'Refuser la demande'
            : 'Annuler la réservation',
        hint: action == 'reject'
            ? 'Explique brièvement la raison du refus'
            : 'Ajoute une justification pour l’étudiant',
        isRequired: action == 'cancel',
      );

      if (!mounted) return;
      if (ownerMessage == null) {
        return;
      }
    }

    if (action == 'accept' || action == 'complete') {
      final confirmed = await _confirmAction(
        title: action == 'accept'
            ? 'Accepter la demande'
            : 'Clôturer la réservation',
        message: action == 'accept'
            ? 'L’étudiant sera notifié et la réservation passera en confirmée.'
            : 'Cette réservation sera marquée comme terminée.',
        confirmLabel: action == 'accept' ? 'Accepter' : 'Terminer',
      );

      if (confirmed != true) {
        return;
      }
    }

    try {
      switch (action) {
        case 'accept':
          await _manageReservationUseCase.accept(
            reservation.id,
            ownerResponseMessage: ownerMessage,
          );
          break;
        case 'reject':
          await _manageReservationUseCase.reject(
            reservation.id,
            ownerResponseMessage: ownerMessage,
          );
          break;
        case 'complete':
          await _manageReservationUseCase.complete(reservation.id);
          break;
        case 'cancel':
          await _manageReservationUseCase.ownerCancel(
            reservation.id,
            reason: ownerMessage,
          );
          break;
      }

      if (!mounted) return;
      final label = switch (action) {
        'accept' => 'Demande acceptée',
        'reject' => 'Demande refusée',
        'complete' => 'Réservation terminée',
        _ => 'Réservation annulée',
      };
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(label)));
      await _loadReservations();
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_prettyError(error))));
    }
  }

  Future<void> _payReservation(ReservationItem reservation) async {
    final allowed = await AuthFlow.ensureAuthenticated(
      context,
      requestedRoute: '/reservations',
    );
    if (!allowed) return;

    setState(() => _paymentReservationId = reservation.id);
    try {
      final checkout = await _manageReservationUseCase.startPayment(
        reservation.id,
      );
      final checkoutUrl = checkout.checkoutUrl;
      if (checkoutUrl == null || checkoutUrl.trim().isEmpty) {
        throw Exception('Lien de paiement Stripe indisponible');
      }

      final uri = Uri.parse(checkoutUrl);
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        throw Exception('Impossible d’ouvrir Stripe Checkout');
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Paiement ouvert dans Stripe. Reviens ici après validation.',
          ),
        ),
      );

      await _pollPaymentStatus(
        reservation.id,
        sessionId: checkout.sessionId,
      );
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_prettyError(error))));
    } finally {
      if (mounted) {
        setState(() => _paymentReservationId = null);
      }
    }
  }

  Future<void> _syncPayment(ReservationItem reservation) async {
    setState(() => _paymentReservationId = reservation.id);
    try {
      await _syncPaymentStatus(reservation.id, showPendingMessage: true);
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_prettyError(error))));
    } finally {
      if (mounted) {
        setState(() => _paymentReservationId = null);
      }
    }
  }

  Future<bool> _syncPaymentStatus(
    int reservationId, {
    String? sessionId,
    bool showPendingMessage = false,
  }) async {
    final payment = await _manageReservationUseCase.syncPayment(
      reservationId,
      sessionId: sessionId,
    );

    if (payment.isPaid) {
      if (!mounted) return true;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Paiement confirmé')),
      );
      await _loadReservations();
      return true;
    }

    if (showPendingMessage && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Paiement non confirmé pour le moment'),
        ),
      );
      await _loadReservations();
    }

    return false;
  }

  Future<void> _pollPaymentStatus(
    int reservationId, {
    String? sessionId,
  }) async {
    for (var attempt = 0; attempt < 10; attempt++) {
      await Future<void>.delayed(const Duration(seconds: 3));
      if (!mounted) return;
      final isPaid = await _syncPaymentStatus(
        reservationId,
        sessionId: sessionId,
      );
      if (isPaid) return;
    }
  }

  Future<void> _proposeAlternativeTime(ReservationItem reservation) async {
    DateTime selectedDate = reservation.visitDate ?? DateTime.now();
    TimeOfDay selectedTime = reservation.visitDate != null
        ? TimeOfDay.fromDateTime(reservation.visitDate!.toLocal())
        : const TimeOfDay(hour: 10, minute: 0);
    final messageController = TextEditingController();

    final payload =
        await showDialog<({DateTime date, TimeOfDay time, String? message})>(
          context: context,
          builder: (dialogContext) {
            return StatefulBuilder(
              builder: (context, setLocalState) {
                Future<void> pickDate() async {
                  final picked = await showDatePicker(
                    context: context,
                    firstDate: DateTime.now(),
                    lastDate: DateTime(DateTime.now().year + 2),
                    initialDate: selectedDate,
                  );
                  if (picked == null) return;
                  setLocalState(() => selectedDate = picked);
                }

                Future<void> pickTime() async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: selectedTime,
                  );
                  if (picked == null) return;
                  setLocalState(() => selectedTime = picked);
                }

                return AlertDialog(
                  title: const Text('Proposer un autre horaire'),
                  content: SizedBox(
                    width: 420,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextButton.icon(
                          onPressed: pickDate,
                          icon: const Icon(Icons.calendar_today_rounded),
                          label: Text(
                            'Date: ${selectedDate.day.toString().padLeft(2, '0')}/${selectedDate.month.toString().padLeft(2, '0')}/${selectedDate.year}',
                          ),
                        ),
                        TextButton.icon(
                          onPressed: pickTime,
                          icon: const Icon(Icons.access_time_rounded),
                          label: Text(
                            'Heure: ${selectedTime.hour.toString().padLeft(2, '0')}:${selectedTime.minute.toString().padLeft(2, '0')}',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: messageController,
                          maxLines: 3,
                          decoration: InputDecoration(
                            hintText: 'Message optionnel pour l’étudiant',
                            border: OutlineInputBorder(
                              borderRadius: AppRadius.circular(14),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(null),
                      child: const Text('Retour'),
                    ),
                    FilledButton(
                      onPressed: () {
                        Navigator.of(dialogContext).pop((
                          date: selectedDate,
                          time: selectedTime,
                          message: messageController.text.trim().isEmpty
                              ? null
                              : messageController.text.trim(),
                        ));
                      },
                      child: const Text('Envoyer la proposition'),
                    ),
                  ],
                );
              },
            );
          },
        );

    messageController.dispose();
    if (payload == null || !mounted) return;

    final totalMinutes = (payload.time.hour * 60) + payload.time.minute;
    if (totalMinutes < 8 * 60 || totalMinutes > 20 * 60) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Horaire invalide: choisis une heure entre 08:00 et 20:00',
          ),
        ),
      );
      return;
    }

    final visitTime =
        '${payload.time.hour.toString().padLeft(2, '0')}:${payload.time.minute.toString().padLeft(2, '0')}';

    try {
      await _manageReservationUseCase.proposeVisitTime(
        reservation.id,
        visitDate: payload.date,
        visitTime: visitTime,
        ownerResponseMessage: payload.message,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nouvel horaire proposé à l’étudiant')),
      );
      await _loadReservations();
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_prettyError(error))));
    }
  }

  Future<String?> _promptOwnerMessage({
    required String title,
    required String hint,
    bool isRequired = false,
  }) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: TextField(
            controller: controller,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: hint,
              border: OutlineInputBorder(borderRadius: AppRadius.circular(14)),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(null),
              child: const Text('Retour'),
            ),
            FilledButton(
              onPressed: () {
                final value = controller.text.trim();
                if (isRequired && value.isEmpty) {
                  return;
                }
                Navigator.of(dialogContext).pop(value);
              },
              child: const Text('Confirmer'),
            ),
          ],
        );
      },
    );
    controller.dispose();
    return result;
  }

  Future<bool?> _confirmAction({
    required String title,
    required String message,
    required String confirmLabel,
    bool destructive = false,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Retour'),
            ),
            FilledButton(
              style: destructive
                  ? FilledButton.styleFrom(backgroundColor: AppColors.error)
                  : null,
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(confirmLabel),
            ),
          ],
        );
      },
    );
  }

  String _prettyError(Object error) {
    final message = error.toString().replaceFirst('Exception: ', '').trim();
    if (message.startsWith('{status:')) {
      return 'Une erreur serveur est survenue. Réessaie dans un instant.';
    }
    return message;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(_isOwner ? 'Demandes reçues' : 'Mes réservations'),
        centerTitle: true,
        backgroundColor: AppColors.background,
        actions: [
          if (_isOwner)
            IconButton(
              tooltip: 'Ajouter un logement',
              onPressed: () async {
                await Navigator.of(context).pushNamed('/add-listing');
              },
              icon: const Icon(Icons.add_home_work_rounded),
            ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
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
                Icons.event_busy_rounded,
                size: 46,
                color: AppColors.primary,
              ),
              const SizedBox(height: 12),
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _loadReservations,
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadReservations,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const AppSpacingInsets.fromLTRB(18, 10, 18, 24),
        children: [
          _buildHeroCard(),
          const SizedBox(height: 16),
          _buildSummaryCards(),
          const SizedBox(height: 18),
          _buildStatusFilters(),
          const SizedBox(height: 16),
          if (_filteredReservations.isEmpty)
            _buildEmptyState()
          else
            ..._filteredReservations.map(
              (reservation) => Padding(
                padding: const AppSpacingInsets.only(bottom: 12),
                child: _ReservationCard(
                  reservation: reservation,
                  isOwner: _isOwner,
                  paymentBusy: _paymentReservationId == reservation.id,
                  onStudentCancel: reservation.canCancel
                      ? () => _cancelReservation(reservation)
                      : null,
                  onPay: !_isOwner && reservation.canPay
                      ? () => _payReservation(reservation)
                      : null,
                  onSyncPayment: !_isOwner && reservation.canSyncPayment
                      ? () => _syncPayment(reservation)
                      : null,
                  onAccept: reservation.canOwnerAccept
                      ? () =>
                            _respondToReservation(reservation, action: 'accept')
                      : null,
                  onReject: reservation.canOwnerReject
                      ? () =>
                            _respondToReservation(reservation, action: 'reject')
                      : null,
                  onComplete: reservation.canOwnerComplete
                      ? () => _respondToReservation(
                          reservation,
                          action: 'complete',
                        )
                      : null,
                  onOwnerCancel: reservation.canOwnerCancel
                      ? () =>
                            _respondToReservation(reservation, action: 'cancel')
                      : null,
                  onProposeTime:
                      reservation.isVisit && reservation.canOwnerAccept
                      ? () => _proposeAlternativeTime(reservation)
                      : null,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeroCard() {
    final title = _isOwner
        ? 'Pilote tes demandes de réservation'
        : 'Suis tes demandes de visite et de séjour';
    final subtitle = _isOwner
        ? 'Accepte, refuse ou clôture les réservations de tes logements depuis un seul écran.'
        : 'Retrouve ici tes demandes en attente, tes réservations confirmées et ton historique.';

    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.hexFF1E40AF, AppColors.hexFF2563EB],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: AppRadius.circular(24),
        boxShadow: [
          AppShadows.custom(
            color: AppColors.primary.withValues(alpha: 0.18),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 44,
            width: 44,
            decoration: BoxDecoration(
              color: AppColors.white.withValues(alpha: 0.14),
              borderRadius: AppRadius.circular(14),
            ),
            child: Icon(
              _isOwner ? Icons.approval_rounded : Icons.calendar_month_rounded,
              color: AppColors.white,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: const AppTextStyles.style(
              color: AppColors.white,
              fontWeight: FontWeight.w900,
              fontSize: 20,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: const AppTextStyles.style(
              color: AppColors.hexFFD9E6FF,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCards() {
    final cards = [
      _SummaryData(
        title: 'En attente',
        value: '$_pendingCount',
        icon: Icons.hourglass_top_rounded,
        color: AppColors.hexFFF59E0B,
      ),
      _SummaryData(
        title: 'Confirmées',
        value: '$_acceptedCount',
        icon: Icons.check_circle_rounded,
        color: AppColors.hexFF16A34A,
      ),
      _SummaryData(
        title: 'Historique',
        value: '$_historyCount',
        icon: Icons.history_rounded,
        color: AppColors.hexFF2563EB,
      ),
    ];

    return Row(
      children: cards
          .map(
            (card) => Expanded(
              child: Padding(
                padding: AppSpacingInsets.only(
                  right: card == cards.last ? 0 : 10,
                ),
                child: _SummaryCard(data: card),
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildStatusFilters() {
    final filters = [
      ('all', 'Tout', _reservations.length),
      ('pending', 'En attente', _pendingCount),
      ('confirmed', 'Confirmées', _acceptedCount),
      ('history', 'Historique', _historyCount),
    ];

    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemBuilder: (context, index) {
          final filter = filters[index];
          final selected = _statusFilter == filter.$1;
          return GestureDetector(
            onTap: () => setState(() => _statusFilter = filter.$1),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const AppSpacingInsets.symmetric(
                horizontal: 16,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: selected ? AppColors.primary : AppColors.white,
                borderRadius: AppRadius.circular(999),
                border: Border.all(
                  color: selected ? AppColors.primary : AppColors.softBorder,
                ),
              ),
              child: Row(
                children: [
                  Text(
                    filter.$2,
                    style: AppTextStyles.style(
                      color: selected ? AppColors.white : AppColors.textDark,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const AppSpacingInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.white.withValues(alpha: 0.18)
                          : AppColors.hexFFF1F5F9,
                      borderRadius: AppRadius.circular(999),
                    ),
                    child: Text(
                      '${filter.$3}',
                      style: AppTextStyles.style(
                        color: selected ? AppColors.white : AppColors.textGrey,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemCount: filters.length,
      ),
    );
  }

  Widget _buildEmptyState() {
    final label = switch (_statusFilter) {
      'pending' =>
        _isOwner
            ? 'Aucune demande en attente pour le moment'
            : 'Tu n’as aucune demande en attente',
      'confirmed' =>
        _isOwner
            ? 'Aucune réservation confirmée'
            : 'Aucune réservation confirmée',
      'history' => 'Aucun historique disponible pour le moment',
      _ =>
        _isOwner
            ? 'Aucune demande de réservation reçue'
            : 'Tu n’as encore effectué aucune réservation',
    };

    return Container(
      margin: const AppSpacingInsets.only(top: 12),
      padding: const AppSpacingInsets.all(26),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(24),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.calendar_month_rounded,
            size: 50,
            color: AppColors.primary,
          ),
          const SizedBox(height: 14),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const AppTextStyles.style(
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _isOwner
                ? 'Les nouvelles demandes apparaîtront ici dès qu’un étudiant réservera un de tes logements.'
                : 'Explore les logements, envoie une visite ou une réservation, puis retrouve le suivi ici.',
            textAlign: TextAlign.center,
            style: const AppTextStyles.style(
              color: AppColors.textGrey,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReservationCard extends StatelessWidget {
  const _ReservationCard({
    required this.reservation,
    required this.isOwner,
    this.paymentBusy = false,
    this.onStudentCancel,
    this.onPay,
    this.onSyncPayment,
    this.onAccept,
    this.onReject,
    this.onComplete,
    this.onOwnerCancel,
    this.onProposeTime,
  });

  final ReservationItem reservation;
  final bool isOwner;
  final bool paymentBusy;
  final VoidCallback? onStudentCancel;
  final VoidCallback? onPay;
  final VoidCallback? onSyncPayment;
  final VoidCallback? onAccept;
  final VoidCallback? onReject;
  final VoidCallback? onComplete;
  final VoidCallback? onOwnerCancel;
  final VoidCallback? onProposeTime;

  @override
  Widget build(BuildContext context) {
    final accentColor = _statusColor(reservation.status);

    return Container(
      padding: const AppSpacingInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(22),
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 46,
                width: 46,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.10),
                  borderRadius: AppRadius.circular(14),
                ),
                child: Icon(
                  reservation.isVisit
                      ? Icons.event_available_rounded
                      : Icons.bedroom_parent_rounded,
                  color: accentColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reservation.propertyTitle,
                      style: const AppTextStyles.style(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      reservation.location,
                      style: const AppTextStyles.style(
                        color: AppColors.textGrey,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              _StatusBadge(status: reservation.status),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _InfoPill(
                icon: reservation.isVisit
                    ? Icons.visibility_rounded
                    : Icons.calendar_today_rounded,
                label: reservation.isVisit ? 'Visite' : 'Réservation',
              ),
              if (reservation.isBooking)
                _InfoPill(
                  icon: Icons.payments_rounded,
                  label: _paymentLabel(reservation.paymentStatus),
                ),
              if (reservation.requestedDate != null)
                _InfoPill(
                  icon: Icons.schedule_rounded,
                  label:
                      'Demandée le ${_dateLabel(reservation.requestedDate)!}',
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (isOwner && (reservation.studentName ?? '').trim().isNotEmpty)
            _MetaRow(
              icon: Icons.person_outline_rounded,
              label: 'Étudiant',
              value: reservation.studentName!,
            ),
          if (isOwner && (reservation.studentEmail ?? '').trim().isNotEmpty)
            _MetaRow(
              icon: Icons.email_outlined,
              label: 'Email',
              value: reservation.studentEmail!,
            ),
          if (!isOwner && (reservation.ownerName ?? '').trim().isNotEmpty)
            _MetaRow(
              icon: Icons.business_outlined,
              label: 'Propriétaire',
              value: reservation.ownerName!,
            ),
          _MetaRow(
            icon: reservation.isVisit
                ? Icons.event_rounded
                : Icons.date_range_rounded,
            label: reservation.isVisit ? 'Date de visite' : 'Période',
            value: reservation.isVisit
                ? (_dateLabel(reservation.visitDate, includeTime: true) ??
                      'À confirmer')
                : _bookingLabel(reservation),
          ),
          if (reservation.isBooking && reservation.paymentAmount != null)
            _MetaRow(
              icon: Icons.credit_card_rounded,
              label: 'Paiement',
              value:
                  '${_paymentLabel(reservation.paymentStatus)} · ${_amountLabel(reservation)}',
            ),
          if (reservation.numberOfMonths != null &&
              reservation.numberOfMonths! > 0)
            _MetaRow(
              icon: Icons.timelapse_rounded,
              label: 'Durée',
              value: '${reservation.numberOfMonths} mois',
            ),
          if ((reservation.message ?? '').trim().isNotEmpty)
            _MessageBox(
              title: isOwner ? 'Message étudiant' : 'Ton message',
              message: reservation.message!,
            ),
          if ((reservation.ownerResponseMessage ?? '').trim().isNotEmpty)
            _MessageBox(
              title: 'Réponse propriétaire',
              message: reservation.ownerResponseMessage!,
            ),
          const SizedBox(height: 14),
          if (isOwner)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (onAccept != null)
                  FilledButton.icon(
                    onPressed: onAccept,
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Accepter'),
                  ),
                if (onReject != null)
                  OutlinedButton.icon(
                    onPressed: onReject,
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const Text('Refuser'),
                  ),
                if (onProposeTime != null)
                  OutlinedButton.icon(
                    onPressed: onProposeTime,
                    icon: const Icon(Icons.schedule_send_rounded, size: 18),
                    label: const Text('Proposer horaire'),
                  ),
                if (onComplete != null)
                  OutlinedButton.icon(
                    onPressed: onComplete,
                    icon: const Icon(Icons.task_alt_rounded, size: 18),
                    label: const Text('Terminer'),
                  ),
                if (onOwnerCancel != null)
                  TextButton.icon(
                    onPressed: onOwnerCancel,
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Annuler'),
                  ),
              ],
            )
          else if (onPay != null ||
              onSyncPayment != null ||
              onStudentCancel != null)
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  if (onPay != null)
                    FilledButton.icon(
                      onPressed: paymentBusy ? null : onPay,
                      icon: Icon(
                        paymentBusy
                            ? Icons.hourglass_top_rounded
                            : Icons.lock_rounded,
                        size: 18,
                      ),
                      label: Text(
                        paymentBusy ? 'Ouverture...' : 'Payer',
                      ),
                    ),
                  if (onSyncPayment != null)
                    OutlinedButton.icon(
                      onPressed: paymentBusy ? null : onSyncPayment,
                      icon: Icon(
                        paymentBusy
                            ? Icons.hourglass_top_rounded
                            : Icons.refresh_rounded,
                        size: 18,
                      ),
                      label: const Text('Actualiser paiement'),
                    ),
                  if (onStudentCancel != null)
                    OutlinedButton.icon(
                      onPressed: paymentBusy ? null : onStudentCancel,
                      icon: const Icon(Icons.close_rounded, size: 18),
                      label: const Text('Annuler la demande'),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static String _bookingLabel(ReservationItem reservation) {
    final start = reservation.startDate ?? '-';
    final end = reservation.endDate ?? '-';
    return '$start -> $end';
  }

  static String _paymentLabel(String status) {
    return switch (status) {
      'paid' => 'Payée',
      'pending' => 'Paiement en cours',
      'failed' => 'Paiement échoué',
      'cancelled' => 'Paiement annulé',
      'refunded' => 'Remboursée',
      'not_required' => 'Sans paiement',
      _ => 'À payer',
    };
  }

  static String _amountLabel(ReservationItem reservation) {
    final amount = reservation.paymentAmount;
    if (amount == null) return 'montant à confirmer';
    final currency = (reservation.paymentCurrency ?? 'tnd').toUpperCase();
    return '${amount.toStringAsFixed(2)} $currency';
  }

  static Color _statusColor(String status) {
    return switch (status) {
      'accepted' => AppColors.hexFF16A34A,
      'rejected' => AppColors.hexFFDC2626,
      'cancelled' => AppColors.hexFF6B7280,
      'completed' => AppColors.hexFF2563EB,
      _ => AppColors.hexFFF59E0B,
    };
  }

  static String? _dateLabel(DateTime? date, {bool includeTime = false}) {
    if (date == null) return null;
    final local = date.toLocal();
    final day =
        '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
    if (!includeTime) {
      return day;
    }
    return '$day à ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
}

class _SummaryData {
  const _SummaryData({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.data});

  final _SummaryData data;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const AppSpacingInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 34,
            width: 34,
            decoration: BoxDecoration(
              color: data.color.withValues(alpha: 0.12),
              borderRadius: AppRadius.circular(12),
            ),
            child: Icon(data.icon, color: data.color, size: 18),
          ),
          const SizedBox(height: 12),
          Text(
            data.value,
            style: const AppTextStyles.style(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            data.title,
            style: const AppTextStyles.style(
              color: AppColors.textGrey,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const AppSpacingInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 30,
            width: 30,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadius.circular(10),
            ),
            child: Icon(icon, size: 16, color: AppColors.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const AppTextStyles.style(
                    color: AppColors.textGrey,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const AppTextStyles.style(
                    color: AppColors.textDark,
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBox extends StatelessWidget {
  const _MessageBox({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const AppSpacingInsets.only(top: 8),
      padding: const AppSpacingInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.hexFFF7F9FC,
        borderRadius: AppRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const AppTextStyles.style(
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            style: const AppTextStyles.style(
              color: AppColors.textGrey,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const AppSpacingInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppColors.primary),
          const SizedBox(width: 6),
          Text(
            label,
            style: const AppTextStyles.style(
              color: AppColors.textDark,
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'accepted' => AppColors.hexFF16A34A,
      'rejected' => AppColors.hexFFDC2626,
      'cancelled' => AppColors.hexFF6B7280,
      'completed' => AppColors.hexFF2563EB,
      _ => AppColors.hexFFF59E0B,
    };

    final label = switch (status) {
      'accepted' => 'Acceptée',
      'rejected' => 'Refusée',
      'cancelled' => 'Annulée',
      'completed' => 'Terminée',
      _ => 'En attente',
    };

    return Container(
      padding: const AppSpacingInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: AppRadius.circular(999),
      ),
      child: Text(
        label,
        style: AppTextStyles.style(color: color, fontWeight: FontWeight.w800),
      ),
    );
  }
}
