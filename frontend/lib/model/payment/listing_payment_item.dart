class ListingPaymentItem {
  const ListingPaymentItem({
    required this.id,
    required this.status,
    required this.amount,
    required this.currency,
    required this.propertyTitle,
    this.propertyCity,
    this.ownerName,
    this.ownerEmail,
    this.rejectionReason,
    this.paidAt,
    this.checkoutUrl,
    this.sessionId,
  });

  final int id;
  final String status;
  final double amount;
  final String currency;
  final String propertyTitle;
  final String? propertyCity;
  final String? ownerName;
  final String? ownerEmail;
  final String? rejectionReason;
  final DateTime? paidAt;
  final String? checkoutUrl;
  final String? sessionId;

  bool get isPending => status == 'pending';
  bool get isPaid => status == 'succeeded';
  bool get isRejected => status == 'rejected';
  bool get canPay => isPending;
  bool get canReject => isPending;

  String get amountLabel =>
      '${amount.toStringAsFixed(2)} ${currency.toUpperCase()}';

  ListingPaymentItem copyWith({
    String? status,
    String? checkoutUrl,
    String? sessionId,
    DateTime? paidAt,
  }) {
    return ListingPaymentItem(
      id: id,
      status: status ?? this.status,
      amount: amount,
      currency: currency,
      propertyTitle: propertyTitle,
      propertyCity: propertyCity,
      ownerName: ownerName,
      ownerEmail: ownerEmail,
      rejectionReason: rejectionReason,
      paidAt: paidAt ?? this.paidAt,
      checkoutUrl: checkoutUrl ?? this.checkoutUrl,
      sessionId: sessionId ?? this.sessionId,
    );
  }
}
