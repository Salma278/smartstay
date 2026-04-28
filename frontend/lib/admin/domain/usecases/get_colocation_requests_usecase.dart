import 'package:smartstay/admin/domain/entities/admin_student_publication.dart';
import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class GetColocationRequestsUseCase {
  const GetColocationRequestsUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<AdminStudentPublicationPage> call({
    String? status,
    int page = 0,
    int pageSize = 25,
  }) {
    return _repository.getColocationRequests(
      status: status,
      page: page,
      pageSize: pageSize,
    );
  }
}
