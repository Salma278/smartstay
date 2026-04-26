import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class ResolveReportUseCase {
  const ResolveReportUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<void> call(int reportId) {
    return _repository.resolveReport(reportId);
  }
}
