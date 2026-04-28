import 'package:smartstay/model/reservations/domain/entities/visit_slots_suggestion.dart';
import 'package:smartstay/model/reservations/domain/repositories/reservation_repository.dart';

class CreateReservationUseCase {
  const CreateReservationUseCase(this._repository);

  final ReservationRepository _repository;

  Future<void> visit({
    required int logementId,
    required DateTime visitDate,
    required String visitTime,
    String? message,
  }) {
    return _repository.createVisitReservation(
      logementId: logementId,
      visitDate: visitDate,
      visitTime: visitTime,
      message: message,
    );
  }

  Future<VisitSlotsSuggestion> availableVisitSlots({
    required int logementId,
    required DateTime visitDate,
    required String preference,
  }) {
    return _repository.fetchAvailableVisitSlots(
      logementId: logementId,
      visitDate: visitDate,
      preference: preference,
    );
  }

  Future<void> booking({
    required int logementId,
    required String startDate,
    required String endDate,
    int? numberOfMonths,
    String? message,
  }) {
    return _repository.createBookingReservation(
      logementId: logementId,
      startDate: startDate,
      endDate: endDate,
      numberOfMonths: numberOfMonths,
      message: message,
    );
  }
}
