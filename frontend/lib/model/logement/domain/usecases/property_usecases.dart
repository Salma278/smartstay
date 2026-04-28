import 'package:smartstay/model/logement/data/repositories/api_property_repository.dart';
import 'package:smartstay/views/home/property.dart';
import 'package:smartstay/views/home/property_filter.dart';

class FetchPropertiesUseCase {
  const FetchPropertiesUseCase(this._repository);
  final ApiPropertyRepository _repository;
  Future<List<Property>> call({PropertyFilter? filter}) => _repository.fetchProperties(filter: filter);
}

class ToggleFavoriteUseCase {
  const ToggleFavoriteUseCase(this._repository);
  final ApiPropertyRepository _repository;
  Future<Property> call(Property property) => _repository.toggleFavorite(property);
}

class FetchPropertyByIdUseCase {
  const FetchPropertyByIdUseCase(this._repository);
  final ApiPropertyRepository _repository;
  Future<Property> call(int logementId) => _repository.fetchPropertyById(logementId);
}

class FetchPropertyReviewsUseCase {
  const FetchPropertyReviewsUseCase(this._repository);
  final ApiPropertyRepository _repository;
  Future<PropertyReviewCollection> call(int logementId) => _repository.fetchPropertyReviews(logementId);
}

class FetchMyPropertyReviewUseCase {
  const FetchMyPropertyReviewUseCase(this._repository);
  final ApiPropertyRepository _repository;
  Future<PropertyReview?> call(int logementId) => _repository.fetchMyPropertyReview(logementId);
}

class CreatePropertyReviewUseCase {
  const CreatePropertyReviewUseCase(this._repository);
  final ApiPropertyRepository _repository;
  Future<void> call({required int logementId, required int rating, String? comment}) =>
      _repository.createPropertyReview(logementId: logementId, rating: rating, comment: comment);
}

class UpdatePropertyReviewUseCase {
  const UpdatePropertyReviewUseCase(this._repository);
  final ApiPropertyRepository _repository;
  Future<void> call({required int reviewId, required int rating, String? comment}) =>
      _repository.updateReview(reviewId: reviewId, rating: rating, comment: comment);
}
