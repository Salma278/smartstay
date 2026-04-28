import 'package:smartstay/model/reservations/domain/repositories/reservation_repository.dart';
import 'package:smartstay/model/reservations/domain/entities/reservation_item.dart';

class FetchReservationsUseCase {
  const FetchReservationsUseCase(this._repository);

  final ReservationRepository _repository;

  Future<List<ReservationItem>> myReservations() {
    return _repository.fetchMyReservations();
  }

  Future<List<ReservationItem>> myBookings({int? userId}) {
    return _repository.fetchMyBookings(userId: userId);
  }

  Future<List<ReservationItem>> ownerReservations() {
    return _repository.fetchOwnerReservations();
  }
}
