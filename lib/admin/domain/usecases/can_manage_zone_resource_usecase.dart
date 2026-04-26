import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';

class CanManageZoneResourceUseCase {
  const CanManageZoneResourceUseCase();

  bool call({
    required AdminAccessProfile accessProfile,
    String? resourceZone,
  }) {
    if (!accessProfile.isActive) {
      return false;
    }
    if (accessProfile.isSuperAdmin) {
      return true;
    }

    final adminZone = accessProfile.adminZone?.trim().toLowerCase() ?? '';
    if (adminZone.isEmpty) {
      return false;
    }

    final normalizedResourceZone = resourceZone?.trim().toLowerCase() ?? '';
    if (normalizedResourceZone.isEmpty) {
      return false;
    }

    return adminZone == normalizedResourceZone;
  }
}
