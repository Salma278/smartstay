import 'package:flutter/material.dart';
import 'package:smartstay/views/reservations/api_reservation_repository.dart';
import 'package:smartstay/views/reservations/reservation_item.dart';

import '../../core/constants/app_color.dart';

class ReservationsPage extends StatefulWidget {
  const ReservationsPage({super.key});

  @override
  State<ReservationsPage> createState() => _ReservationsPageState();
}

class _ReservationsPageState extends State<ReservationsPage> {
  final ApiReservationRepository _reservationRepository =
      ApiReservationRepository();

  bool _isLoading = true;
  String? _errorMessage;
  List<ReservationItem> _reservations = const [];

  @override
  void initState() {
    super.initState();
    _loadReservations();
  }

  Future<void> _loadReservations() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final data = await _reservationRepository.fetchMyReservations();
      if (!mounted) return;
      setState(() {
        _reservations = data;
      });
    } catch (error) {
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
    try {
      await _reservationRepository.cancelReservation(reservation.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Réservation annulée')),
      );
      await _loadReservations();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Mes réservations'),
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
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.event_busy_rounded,
                size: 46,
                color: AppColors.primary,
              ),
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
              ),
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

    if (_reservations.isEmpty) {
      return const Center(
        child: Text(
          'Aucune réservation pour le moment',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadReservations,
      child: ListView.separated(
        padding: const EdgeInsets.all(18),
        itemCount: _reservations.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final reservation = _reservations[index];
          return Container(
            padding: const EdgeInsets.all(16),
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
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        reservation.propertyTitle,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    _StatusBadge(status: reservation.status),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  reservation.location,
                  style: const TextStyle(
                    color: AppColors.textGrey,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  reservation.type == 'visit'
                      ? 'Visite: ${_dateLabel(reservation.visitDate) ?? 'à confirmer'}'
                      : 'Séjour: ${reservation.startDate ?? '-'} -> ${reservation.endDate ?? '-'}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if ((reservation.message ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text('Message: ${reservation.message!}'),
                ],
                if ((reservation.ownerResponseMessage ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text('Réponse owner: ${reservation.ownerResponseMessage!}'),
                ],
                if (reservation.canCancel) ...[
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton(
                      onPressed: () => _cancelReservation(reservation),
                      child: const Text('Annuler'),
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

  String? _dateLabel(DateTime? date) {
    if (date == null) return null;
    final local = date.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'accepted' => Colors.green,
      'rejected' => Colors.red,
      'cancelled' => Colors.grey,
      'completed' => Colors.blue,
      _ => Colors.orange,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status,
        style: TextStyle(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}
