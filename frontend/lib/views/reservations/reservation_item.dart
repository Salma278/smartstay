class ReservationItem {
  const ReservationItem({
    required this.id,
    required this.type,
    required this.status,
    required this.propertyTitle,
    required this.location,
    required this.requestedDate,
    this.visitDate,
    this.startDate,
    this.endDate,
    this.numberOfMonths,
    this.message,
    this.ownerResponseMessage,
  });

  final int id;
  final String type;
  final String status;
  final String propertyTitle;
  final String location;
  final DateTime? requestedDate;
  final DateTime? visitDate;
  final String? startDate;
  final String? endDate;
  final int? numberOfMonths;
  final String? message;
  final String? ownerResponseMessage;

  bool get canCancel => status == 'pending' || status == 'accepted';
}
