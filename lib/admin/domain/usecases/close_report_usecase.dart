import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class CloseReportUseCase {
  const CloseReportUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<void> call(int reportId) {
    return _repository.closeReport(reportId);
  }
}
