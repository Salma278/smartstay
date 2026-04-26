import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';

class CanManageConversationsUseCase {
  const CanManageConversationsUseCase();

  bool call(AdminAccessProfile accessProfile) {
    return accessProfile.isActive;
  }
}
