import 'package:flutter/material.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/model/payment/listing_payment_item.dart';
import 'package:smartstay/services/payment/api_payment_repository.dart';

const List<String> _paymentRejectionReasons = [
  'Paiement non confirmé par Stripe',
  'Montant incorrect',
  'Transaction suspecte ou invalide',
  'Compte propriétaire non conforme',
  'Logement non éligible à la publication',
  'Documents ou informations manquants',
  'Autre',
];

class PaymentsManagementPage extends StatefulWidget {
  const PaymentsManagementPage({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<PaymentsManagementPage> createState() => _PaymentsManagementPageState();
}

class _PaymentsManagementPageState extends State<PaymentsManagementPage> {
  final ApiPaymentRepository _repository = ApiPaymentRepository();
  final TextEditingController _searchController = TextEditingController();

  bool _isLoading = true;
  String? _errorMessage;
  String _statusFilter = '';
  List<ListingPaymentItem> _payments = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await _repository.listAdminPayments(
        status: _statusFilter,
        search: _searchController.text,
        pageSize: 100,
      );
      if (!mounted) return;
      setState(() {
        _payments = result['data'] as List<ListingPaymentItem>? ?? const [];
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _reject(ListingPaymentItem payment) async {
    final controller = TextEditingController();
    String? selectedReason;
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final isOther = selectedReason == 'Autre';
            final customReason = controller.text.trim();
            final canReject =
                selectedReason != null && (!isOther || customReason.length >= 6);

            return AlertDialog(
              title: const Text('Refuser le paiement'),
              content: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Choisir la cause du refus',
                        style: AppTextStyles.style(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      ..._paymentRejectionReasons.map(
                        (reason) => RadioListTile<String>(
                          value: reason,
                          groupValue: selectedReason,
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(reason),
                          onChanged: (value) {
                            setDialogState(() => selectedReason = value);
                          },
                        ),
                      ),
                      if (isOther) ...[
                        const SizedBox(height: 10),
                        TextField(
                          controller: controller,
                          maxLines: 3,
                          onChanged: (_) => setDialogState(() {}),
                          decoration: const InputDecoration(
                            hintText: 'Écrire la cause du refus',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Annuler'),
                ),
                FilledButton(
                  onPressed: canReject
                      ? () => Navigator.of(dialogContext).pop(
                            isOther ? customReason : selectedReason,
                          )
                      : null,
                  child: const Text('Refuser'),
                ),
              ],
            );
          },
        );
      },
    );
    controller.dispose();
    if (reason == null || reason.trim().isEmpty) return;

    try {
      await _repository.rejectPayment(payment.id, reason: reason);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Paiement refusé')));
      await _load();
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
    final content = _buildContent();
    if (widget.embedded) return content;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Paiements'),
        backgroundColor: AppColors.background,
      ),
      body: Padding(padding: const AppSpacingInsets.all(20), child: content),
    );
  }

  Widget _buildContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFilters(),
        const SizedBox(height: 16),
        _buildSummary(),
        const SizedBox(height: 16),
        if (_isLoading)
          const Center(
            child: Padding(
              padding: AppSpacingInsets.all(32),
              child: CircularProgressIndicator(),
            ),
          )
        else if (_errorMessage != null)
          _StateBox(text: _errorMessage!, icon: Icons.error_outline_rounded)
        else if (_payments.isEmpty)
          const _StateBox(
            text: 'Aucun paiement ne correspond aux filtres',
            icon: Icons.payments_outlined,
          )
        else
          _PaymentsTable(payments: _payments, onReject: _reject),
      ],
    );
  }

  Widget _buildFilters() {
    final filters = const [
      ('', 'Tous'),
      ('pending', 'En attente'),
      ('succeeded', 'Payés'),
      ('rejected', 'Refusés'),
      ('failed', 'Échoués'),
    ];

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 320,
          child: TextField(
            controller: _searchController,
            onSubmitted: (_) => _load(),
            decoration: InputDecoration(
              hintText: 'Rechercher logement ou propriétaire',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: AppColors.white,
              border: OutlineInputBorder(
                borderRadius: AppRadius.circular(16),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
          ),
        ),
        ...filters.map((filter) {
          final selected = _statusFilter == filter.$1;
          return ChoiceChip(
            label: Text(filter.$2),
            selected: selected,
            onSelected: (_) {
              setState(() => _statusFilter = filter.$1);
              _load();
            },
          );
        }),
        IconButton.filledTonal(
          tooltip: 'Actualiser',
          onPressed: _load,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    );
  }

  Widget _buildSummary() {
    final pending = _payments.where((item) => item.status == 'pending').length;
    final paid = _payments.where((item) => item.status == 'succeeded').length;
    final rejected = _payments
        .where((item) => item.status == 'rejected')
        .length;

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _SummaryChip(
          label: 'En attente',
          value: '$pending',
          color: AppColors.hexFFF59E0B,
        ),
        _SummaryChip(
          label: 'Payés',
          value: '$paid',
          color: AppColors.hexFF16A34A,
        ),
        _SummaryChip(
          label: 'Refusés',
          value: '$rejected',
          color: AppColors.error,
        ),
      ],
    );
  }
}

class _PaymentsTable extends StatelessWidget {
  const _PaymentsTable({required this.payments, required this.onReject});

  final List<ListingPaymentItem> payments;
  final ValueChanged<ListingPaymentItem> onReject;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Logement')),
            DataColumn(label: Text('Propriétaire')),
            DataColumn(label: Text('Montant')),
            DataColumn(label: Text('Statut')),
            DataColumn(label: Text('Action')),
          ],
          rows: payments.map((payment) {
            final status = _statusLabel(payment.status);
            return DataRow(
              cells: [
                DataCell(Text(payment.propertyTitle)),
                DataCell(Text(payment.ownerName ?? payment.ownerEmail ?? '-')),
                DataCell(Text(payment.amountLabel)),
                DataCell(_StatusBadge(label: status.$1, color: status.$2)),
                DataCell(
                  payment.status == 'succeeded' || payment.status == 'rejected'
                      ? const Text('-')
                      : TextButton.icon(
                          onPressed: () => onReject(payment),
                          icon: const Icon(Icons.block_rounded, size: 18),
                          label: const Text('Refuser'),
                        ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  static (String, Color) _statusLabel(String status) {
    return switch (status) {
      'succeeded' => ('Payé', AppColors.hexFF16A34A),
      'rejected' => ('Refusé', AppColors.error),
      'failed' => ('Échoué', AppColors.error),
      'cancelled' => ('Annulé', AppColors.error),
      _ => ('En attente', AppColors.hexFFF59E0B),
    };
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const AppSpacingInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.payments_rounded, color: color, size: 20),
          const SizedBox(width: 8),
          Text(
            '$label: $value',
            style: const AppTextStyles.style(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.color});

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

class _StateBox extends StatelessWidget {
  const _StateBox({required this.text, required this.icon});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Icon(icon, size: 42, color: AppColors.primary),
          const SizedBox(height: 10),
          Text(text, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
