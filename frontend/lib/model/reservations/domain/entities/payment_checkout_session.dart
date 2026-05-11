class PaymentCheckoutSession {
  const PaymentCheckoutSession({
    required this.reservationId,
    required this.status,
    this.provider,
    this.amount,
    this.currency,
    this.paidAt,
    this.sessionId,
    this.checkoutUrl,
  });

  final int reservationId;
  final String status;
  final String? provider;
  final double? amount;
  final String? currency;
  final DateTime? paidAt;
  final String? sessionId;
  final String? checkoutUrl;

  bool get isPaid => status == 'paid';
}
