import 'package:flutter/material.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/model/payment/listing_payment_item.dart';
import 'package:smartstay/services/payment/api_payment_repository.dart';
import 'package:url_launcher/url_launcher.dart';

class OwnerPaymentsPage extends StatefulWidget {
  const OwnerPaymentsPage({super.key, this.initialPaymentId});

  final int? initialPaymentId;

  @override
  State<OwnerPaymentsPage> createState() => _OwnerPaymentsPageState();
}

class _OwnerPaymentsPageState extends State<OwnerPaymentsPage> {
  final ApiPaymentRepository _repository = ApiPaymentRepository();

  bool _isLoading = true;
  int? _busyPaymentId;
  String? _errorMessage;
  List<ListingPaymentItem> _payments = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final payments = await _repository.listMyPayments();
      if (!mounted) return;
      setState(() => _payments = payments);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pay(ListingPaymentItem payment) async {
    setState(() => _busyPaymentId = payment.id);
    try {
      final checkout = await _repository.createCheckoutSession(payment.id);
      final checkoutUrl = checkout.checkoutUrl;
      if (checkoutUrl == null || checkoutUrl.trim().isEmpty) {
        throw Exception('Lien Stripe indisponible');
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
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) setState(() => _busyPaymentId = null);
    }
  }

  Future<void> _sync(ListingPaymentItem payment) async {
    setState(() => _busyPaymentId = payment.id);
    try {
      final synced = await _repository.syncPayment(
        payment.id,
        sessionId: payment.sessionId,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            synced.isPaid
                ? 'Paiement confirmé'
                : 'Paiement non confirmé pour le moment',
          ),
        ),
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) setState(() => _busyPaymentId = null);
    }
  }

  Future<void> _reject(ListingPaymentItem payment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Refuser le paiement ?'),
        content: const Text(
          'Le logement restera accepté par admin, mais il ne sera pas visible dans l’accueil.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Refuser'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _busyPaymentId = payment.id);
    try {
      await _repository.rejectMyPayment(payment.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Paiement refusé')),
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) setState(() => _busyPaymentId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Paiements logements'),
        backgroundColor: AppColors.background,
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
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
          padding: const AppSpacingInsets.all(20),
          child: Text(_errorMessage!, textAlign: TextAlign.center),
        ),
      );
    }

    if (_payments.isEmpty) {
      return const Center(child: Text('Aucun paiement pour le moment'));
    }

    final initialId = widget.initialPaymentId;
    final sorted = [..._payments]
      ..sort((a, b) {
        if (a.id == initialId) return -1;
        if (b.id == initialId) return 1;
        return b.id.compareTo(a.id);
      });

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const AppSpacingInsets.all(16),
        itemCount: sorted.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final payment = sorted[index];
          return _PaymentCard(
            payment: payment,
            busy: _busyPaymentId == payment.id,
            onPay: payment.canPay ? () => _pay(payment) : null,
            onSync: payment.isPending ? () => _sync(payment) : null,
            onReject: payment.canReject ? () => _reject(payment) : null,
          );
        },
      ),
    );
  }
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({
    required this.payment,
    required this.busy,
    this.onPay,
    this.onSync,
    this.onReject,
  });

  final ListingPaymentItem payment;
  final bool busy;
  final VoidCallback? onPay;
  final VoidCallback? onSync;
  final VoidCallback? onReject;

  @override
  Widget build(BuildContext context) {
    final color = switch (payment.status) {
      'succeeded' => AppColors.hexFF16A34A,
      'rejected' || 'failed' || 'cancelled' => AppColors.error,
      _ => AppColors.hexFFF59E0B,
    };
    final label = switch (payment.status) {
      'succeeded' => 'Payé',
      'rejected' => 'Refusé',
      'failed' => 'Échoué',
      'cancelled' => 'Annulé',
      _ => 'En attente',
    };

    return Container(
      padding: const AppSpacingInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: AppRadius.circular(14),
                ),
                child: Icon(Icons.payments_rounded, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      payment.propertyTitle,
                      style: const AppTextStyles.style(
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      payment.propertyCity ?? 'Localisation indisponible',
                      style: const AppTextStyles.style(
                        color: AppColors.textGrey,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              _Badge(label: label, color: color),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Montant: ${payment.amountLabel}',
            style: const AppTextStyles.style(
              color: AppColors.textDark,
              fontWeight: FontWeight.w800,
            ),
          ),
          if ((payment.rejectionReason ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Motif: ${payment.rejectionReason}',
              style: const AppTextStyles.style(
                color: AppColors.error,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (onPay != null)
                FilledButton.icon(
                  onPressed: busy ? null : onPay,
                  icon: Icon(
                    busy ? Icons.hourglass_top_rounded : Icons.lock_rounded,
                    size: 18,
                  ),
                  label: Text(busy ? 'Ouverture...' : 'Payer maintenant'),
                ),
              if (onSync != null)
                OutlinedButton.icon(
                  onPressed: busy ? null : onSync,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Actualiser'),
                ),
              if (onReject != null)
                TextButton.icon(
                  onPressed: busy ? null : onReject,
                  icon: const Icon(Icons.block_rounded, size: 18),
                  label: const Text('Refuser de payer'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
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
