import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class DeleteReviewUseCase {
  const DeleteReviewUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<void> call(int reviewId) {
    return _repository.deleteReview(reviewId);
  }
}
