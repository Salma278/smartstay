import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';

class CanManageUsersUseCase {
  const CanManageUsersUseCase();

  bool call(AdminAccessProfile accessProfile) {
    return accessProfile.isActive;
  }
}
