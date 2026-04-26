import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';

class CanViewAuditLogsUseCase {
  const CanViewAuditLogsUseCase();

  bool call(AdminAccessProfile accessProfile) {
    return accessProfile.isActive && accessProfile.isSuperAdmin;
  }
}
