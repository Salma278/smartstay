import 'package:smartstay/model/reservations/domain/repositories/reservation_repository.dart';
import 'package:smartstay/model/reservations/domain/entities/payment_checkout_session.dart';

class ManageReservationUseCase {
  const ManageReservationUseCase(this._repository);

  final ReservationRepository _repository;

  Future<void> cancel(int reservationId) {
    return _repository.cancelReservation(reservationId);
  }

  Future<void> accept(int reservationId, {String? ownerResponseMessage}) {
    return _repository.acceptReservation(
      reservationId,
      ownerResponseMessage: ownerResponseMessage,
    );
  }

  Future<void> reject(int reservationId, {String? ownerResponseMessage}) {
    return _repository.rejectReservation(
      reservationId,
      ownerResponseMessage: ownerResponseMessage,
    );
  }

  Future<void> complete(int reservationId) {
    return _repository.completeReservation(reservationId);
  }

  Future<void> ownerCancel(int reservationId, {String? reason}) {
    return _repository.ownerCancelReservation(reservationId, reason: reason);
  }

  Future<PaymentCheckoutSession> startPayment(int reservationId) {
    return _repository.createPaymentCheckoutSession(reservationId);
  }

  Future<PaymentCheckoutSession> syncPayment(
    int reservationId, {
    String? sessionId,
  }) {
    return _repository.syncPayment(reservationId, sessionId: sessionId);
  }

  Future<PaymentCheckoutSession> paymentStatus(int reservationId) {
    return _repository.fetchPaymentStatus(reservationId);
  }

  Future<void> proposeVisitTime(
    int reservationId, {
    required DateTime visitDate,
    required String visitTime,
    String? ownerResponseMessage,
  }) {
    return _repository.proposeVisitTime(
      reservationId,
      visitDate: visitDate,
      visitTime: visitTime,
      ownerResponseMessage: ownerResponseMessage,
    );
  }
}
