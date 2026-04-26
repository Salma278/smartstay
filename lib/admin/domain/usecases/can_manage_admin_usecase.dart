import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';

class CanManageAdminUseCase {
  const CanManageAdminUseCase();

  bool call(AdminAccessProfile accessProfile) {
    return accessProfile.isActive && accessProfile.isSuperAdmin;
  }
}
