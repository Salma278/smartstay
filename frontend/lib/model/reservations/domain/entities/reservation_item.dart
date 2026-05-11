class ReservationItem {
  const ReservationItem({
    required this.id,
    required this.type,
    required this.status,
    required this.propertyTitle,
    required this.location,
    required this.requestedDate,
    this.propertyId,
    this.studentName,
    this.studentEmail,
    this.ownerName,
    this.visitDate,
    this.startDate,
    this.endDate,
    this.numberOfMonths,
    this.message,
    this.ownerResponseMessage,
    this.paymentStatus = 'unpaid',
    this.paymentProvider,
    this.paymentCurrency,
    this.paymentAmount,
    this.paidAt,
  });

  final int id;
  final String type;
  final String status;
  final String propertyTitle;
  final String location;
  final DateTime? requestedDate;
  final int? propertyId;
  final String? studentName;
  final String? studentEmail;
  final String? ownerName;
  final DateTime? visitDate;
  final String? startDate;
  final String? endDate;
  final int? numberOfMonths;
  final String? message;
  final String? ownerResponseMessage;
  final String paymentStatus;
  final String? paymentProvider;
  final String? paymentCurrency;
  final double? paymentAmount;
  final DateTime? paidAt;

  bool get canCancel => status == 'pending' || status == 'accepted';
  bool get canOwnerAccept => status == 'pending';
  bool get canOwnerReject => status == 'pending';
  bool get canOwnerComplete => status == 'accepted';
  bool get canOwnerCancel => status == 'pending' || status == 'accepted';
  bool get isVisit => type == 'visit';
  bool get isBooking => type == 'booking';
  bool get isPaid => paymentStatus == 'paid';
  bool get canPay => isBooking && status == 'accepted' && !isPaid;
  bool get canSyncPayment => isBooking && paymentStatus == 'pending';
}
