import 'package:smartstay/model/reservations/domain/entities/reservation_item.dart';
import 'package:smartstay/model/reservations/domain/entities/payment_checkout_session.dart';
import 'package:smartstay/model/reservations/domain/entities/visit_slots_suggestion.dart';

abstract class ReservationRepository {
  Future<List<ReservationItem>> fetchMyReservations();
  Future<List<ReservationItem>> fetchMyBookings({int? userId});
  Future<List<ReservationItem>> fetchOwnerReservations();

  Future<void> createVisitReservation({
    required int logementId,
    required DateTime visitDate,
    required String visitTime,
    String? message,
  });

  Future<VisitSlotsSuggestion> fetchAvailableVisitSlots({
    required int logementId,
    required DateTime visitDate,
    required String preference,
  });

  Future<void> createBookingReservation({
    required int logementId,
    required String startDate,
    required String endDate,
    int? numberOfMonths,
    String? message,
  });

  Future<void> cancelReservation(int reservationId);
  Future<void> acceptReservation(
    int reservationId, {
    String? ownerResponseMessage,
  });
  Future<void> rejectReservation(
    int reservationId, {
    String? ownerResponseMessage,
  });
  Future<void> completeReservation(int reservationId);
  Future<void> ownerCancelReservation(int reservationId, {String? reason});
  Future<PaymentCheckoutSession> createPaymentCheckoutSession(int reservationId);
  Future<PaymentCheckoutSession> syncPayment(
    int reservationId, {
    String? sessionId,
  });
  Future<PaymentCheckoutSession> fetchPaymentStatus(int reservationId);
  Future<void> proposeVisitTime(
    int reservationId, {
    required DateTime visitDate,
    required String visitTime,
    String? ownerResponseMessage,
  });
}
