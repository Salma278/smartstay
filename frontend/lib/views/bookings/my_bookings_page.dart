import 'package:flutter/material.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/utils/auth_flow.dart';
import 'package:smartstay/model/auth/domain/entities/auth_session.dart';
import 'package:smartstay/model/reservations/domain/entities/reservation_item.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_color.dart';

class MyBookingsPage extends StatefulWidget {
  const MyBookingsPage({super.key});

  @override
  State<MyBookingsPage> createState() => _MyBookingsPageState();
}

class _MyBookingsPageState extends State<MyBookingsPage> {
  final _fetchReservationsUseCase =
      InjectionContainer.I.reservations.fetchReservationsUseCase;
  final _manageReservationUseCase =
      InjectionContainer.I.reservations.manageReservationUseCase;
  final _getSavedSessionUseCase =
      InjectionContainer.I.auth.getSavedSessionUseCase;

  bool _isLoading = true;
  String? _errorMessage;
  AuthSession? _session;
  List<ReservationItem> _bookings = const [];
  int? _paymentBookingId;

  @override
  void initState() {
    super.initState();
    _loadBookings();
  }

  Future<void> _loadBookings() async {
    final allowed = await AuthFlow.ensureAuthenticated(
      context,
      requestedRoute: '/my-bookings',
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

      final bookings = await _fetchReservationsUseCase.myBookings(
        userId: session.userId,
      );

      if (!mounted) return;
      setState(() {
        _session = session;
        _bookings = bookings;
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

  Future<void> _cancelBooking(ReservationItem booking) async {
    final allowed = await AuthFlow.ensureAuthenticated(
      context,
      requestedRoute: '/my-bookings',
    );
    if (!allowed) return;

    try {
      await _manageReservationUseCase.cancel(booking.id);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Reservation annulee')));
      await _loadBookings();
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
    }
  }

  Future<void> _payBooking(ReservationItem booking) async {
    setState(() => _paymentBookingId = booking.id);
    try {
      final checkout = await _manageReservationUseCase.startPayment(booking.id);
      final checkoutUrl = checkout.checkoutUrl;
      if (checkoutUrl == null || checkoutUrl.trim().isEmpty) {
        throw Exception('Lien de paiement Stripe indisponible');
      }

      final launched = await launchUrl(
        Uri.parse(checkoutUrl),
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        throw Exception('Impossible d’ouvrir Stripe Checkout');
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Paiement ouvert. Reviens ici après validation.'),
        ),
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _paymentBookingId = null);
      }
    }
  }

  Future<void> _syncBookingPayment(ReservationItem booking) async {
    setState(() => _paymentBookingId = booking.id);
    try {
      final payment = await _manageReservationUseCase.syncPayment(booking.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            payment.isPaid
                ? 'Paiement confirmé'
                : 'Paiement non confirmé pour le moment',
          ),
        ),
      );
      await _loadBookings();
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
      if (mounted) {
        setState(() => _paymentBookingId = null);
      }
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'accepted':
      case 'confirmed':
        return 'confirmed';
      case 'cancelled':
        return 'cancelled';
      default:
        return 'pending';
    }
  }

  Color _statusColor(String status) {
    switch (_statusLabel(status)) {
      case 'confirmed':
        return AppColors.hexFF16A34A;
      case 'cancelled':
        return AppColors.hexFF6B7280;
      default:
        return AppColors.hexFFF59E0B;
    }
  }

  String _paymentLabel(String status) {
    switch (status) {
      case 'paid':
        return 'Payée';
      case 'pending':
        return 'Paiement en cours';
      case 'failed':
        return 'Paiement échoué';
      case 'cancelled':
        return 'Paiement annulé';
      default:
        return 'À payer';
    }
  }

  Color _paymentColor(String status) {
    switch (status) {
      case 'paid':
        return AppColors.hexFF16A34A;
      case 'pending':
        return AppColors.hexFFF59E0B;
      case 'failed':
      case 'cancelled':
        return AppColors.error;
      default:
        return AppColors.hexFF2563EB;
    }
  }

  String _amountLabel(ReservationItem booking) {
    final amount = booking.paymentAmount;
    if (amount == null) return '';
    final currency = (booking.paymentCurrency ?? 'tnd').toUpperCase();
    return ' · ${amount.toStringAsFixed(2)} $currency';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Mes reservations'),
        centerTitle: true,
        backgroundColor: AppColors.background,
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
              const Icon(Icons.error_outline_rounded, size: 42),
              const SizedBox(height: 10),
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _loadBookings,
                child: const Text('Reessayer'),
              ),
            ],
          ),
        ),
      );
    }

    if (_bookings.isEmpty) {
      return const Center(
        child: Text(
          'Aucune reservation pour le moment',
          style: AppTextStyles.style(
            color: AppColors.textGrey,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadBookings,
      child: ListView.separated(
        padding: const AppSpacingInsets.fromLTRB(16, 16, 16, 24),
        itemCount: _bookings.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final booking = _bookings[index];
          final status = _statusLabel(booking.status);
          final statusColor = _statusColor(booking.status);
          final paymentColor = _paymentColor(booking.paymentStatus);
          final paymentBusy = _paymentBookingId == booking.id;
          final date = booking.requestedDate;
          final dateLabel = date == null
              ? '-'
              : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

          return Container(
            padding: const AppSpacingInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: AppRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  booking.propertyTitle,
                  style: const AppTextStyles.style(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  booking.location,
                  style: const AppTextStyles.style(
                    color: AppColors.textGrey,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      'Date: $dateLabel',
                      style: const AppTextStyles.style(
                        color: AppColors.textDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const AppSpacingInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.12),
                        borderRadius: AppRadius.circular(999),
                      ),
                      child: Text(
                        status,
                        style: AppTextStyles.style(
                          color: statusColor,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const AppSpacingInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: paymentColor.withValues(alpha: 0.12),
                    borderRadius: AppRadius.circular(999),
                  ),
                  child: Text(
                    '${_paymentLabel(booking.paymentStatus)}${_amountLabel(booking)}',
                    style: AppTextStyles.style(
                      color: paymentColor,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if ((booking.canPay ||
                        booking.canSyncPayment ||
                        booking.canCancel) &&
                    _session?.isOwner != true) ...[
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.end,
                      children: [
                        if (booking.canPay)
                          FilledButton.icon(
                            onPressed: paymentBusy
                                ? null
                                : () => _payBooking(booking),
                            icon: Icon(
                              paymentBusy
                                  ? Icons.hourglass_top_rounded
                                  : Icons.lock_rounded,
                              size: 18,
                            ),
                            label: Text(paymentBusy ? 'Ouverture...' : 'Payer'),
                          ),
                        if (booking.canSyncPayment)
                          OutlinedButton.icon(
                            onPressed: paymentBusy
                                ? null
                                : () => _syncBookingPayment(booking),
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('Actualiser paiement'),
                          ),
                        if (booking.canCancel)
                          OutlinedButton(
                            onPressed: paymentBusy
                                ? null
                                : () => _cancelBooking(booking),
                            child: const Text('Annuler'),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
