import 'package:smartstay/admin/data/repositories/api_admin_auth_repository.dart';
import 'package:smartstay/admin/data/repositories/api_admin_management_repository.dart';
import 'package:smartstay/admin/domain/usecases/admin_login_usecase.dart';
import 'package:smartstay/admin/domain/usecases/approve_logement_usecase.dart';
import 'package:smartstay/admin/domain/usecases/block_user_usecase.dart';
import 'package:smartstay/admin/domain/usecases/can_manage_admin_usecase.dart';
import 'package:smartstay/admin/domain/usecases/can_manage_conversations_usecase.dart';
import 'package:smartstay/admin/domain/usecases/can_manage_users_usecase.dart';
import 'package:smartstay/admin/domain/usecases/can_manage_zone_resource_usecase.dart';
import 'package:smartstay/admin/domain/usecases/can_view_audit_logs_usecase.dart';
import 'package:smartstay/admin/domain/usecases/close_report_usecase.dart';
import 'package:smartstay/admin/domain/usecases/create_admin_usecase.dart';
import 'package:smartstay/admin/domain/usecases/create_owner_usecase.dart';
import 'package:smartstay/admin/domain/usecases/create_student_usecase.dart';
import 'package:smartstay/admin/domain/usecases/delete_colocation_request_usecase.dart';
import 'package:smartstay/admin/domain/usecases/delete_logement_usecase.dart';
import 'package:smartstay/admin/domain/usecases/delete_review_usecase.dart';
import 'package:smartstay/admin/domain/usecases/delete_user_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_admin_activity_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_admin_access_profile_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_admin_dashboard_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_colocation_requests_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_conversations_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_logements_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_reports_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_reviews_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_user_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_users_usecase.dart';
import 'package:smartstay/admin/domain/usecases/reject_logement_usecase.dart';
import 'package:smartstay/admin/domain/usecases/resolve_report_usecase.dart';
import 'package:smartstay/admin/domain/usecases/update_logement_usecase.dart';
import 'package:smartstay/admin/domain/usecases/update_user_usecase.dart';
import 'package:smartstay/model/auth/data/repositories/api_auth_repository.dart';
import 'package:smartstay/model/auth/domain/usecases/clear_session_use_case.dart';
import 'package:smartstay/model/auth/domain/usecases/sign_in_use_case.dart';
import 'package:smartstay/model/logement/data/repositories/api_owner_listing_repository.dart';
import 'package:smartstay/model/profile/data/repositories/api_account_repository.dart';
import 'package:smartstay/views/chat/api_chat_repository.dart';
import 'package:smartstay/views/chat/api_notification_repository.dart';
import 'package:smartstay/views/home/api_property_repository.dart';
import 'package:smartstay/views/reservations/api_reservation_repository.dart';

class InjectionContainer {
  InjectionContainer._internal();

  static final InjectionContainer I = InjectionContainer._internal();

  late final ApiAuthRepository _authRepository = ApiAuthRepository();
  late final ApiAccountRepository _accountRepository = ApiAccountRepository(
    authRepository: _authRepository,
  );
  late final ApiPropertyRepository _propertyRepository = ApiPropertyRepository(
    authRepository: _authRepository,
  );
  late final ApiOwnerListingRepository _ownerListingRepository =
      ApiOwnerListingRepository(authRepository: _authRepository);
  late final ApiChatRepository _chatRepository = ApiChatRepository(
    authRepository: _authRepository,
  );
  late final ApiNotificationRepository _notificationRepository =
      ApiNotificationRepository(authRepository: _authRepository);
  late final ApiReservationRepository _reservationRepository =
      ApiReservationRepository(authRepository: _authRepository);
  late final ApiAdminManagementRepository _adminRepository =
      ApiAdminManagementRepository(authRepository: _authRepository);

  ApiAuthRepository get authRepository => _authRepository;
  ApiAccountRepository get accountRepository => _accountRepository;
  ApiPropertyRepository get propertyRepository => _propertyRepository;
  ApiOwnerListingRepository get ownerListingRepository =>
      _ownerListingRepository;
  ApiChatRepository get chatRepository => _chatRepository;
  ApiNotificationRepository get notificationRepository =>
      _notificationRepository;
  ApiReservationRepository get reservationRepository => _reservationRepository;

  late final AuthDI auth = AuthDI._(
    signInUseCase: SignInUseCase(_authRepository),
    clearSessionUseCase: ClearSessionUseCase(_authRepository),
  );

  late final AdminDI admin = AdminDI._(
    adminLoginUseCase: AdminLoginUseCase(
      ApiAdminAuthRepository(authRepository: _authRepository),
    ),
    getAdminDashboardUseCase: GetAdminDashboardUseCase(_adminRepository),
    getAdminAccessProfileUseCase: GetAdminAccessProfileUseCase(
      _adminRepository,
    ),
    canManageAdminUseCase: const CanManageAdminUseCase(),
    canManageUsersUseCase: const CanManageUsersUseCase(),
    canManageConversationsUseCase: const CanManageConversationsUseCase(),
    canViewAuditLogsUseCase: const CanViewAuditLogsUseCase(),
    canManageZoneResourceUseCase: const CanManageZoneResourceUseCase(),
    approveLogementUseCase: ApproveLogementUseCase(_adminRepository),
    rejectLogementUseCase: RejectLogementUseCase(_adminRepository),
    createStudentUseCase: CreateStudentUseCase(_adminRepository),
    createOwnerUseCase: CreateOwnerUseCase(_adminRepository),
    createAdminUseCase: CreateAdminUseCase(_adminRepository),
    getUsersUseCase: GetUsersUseCase(_adminRepository),
    getUserUseCase: GetUserUseCase(_adminRepository),
    updateUserUseCase: UpdateUserUseCase(_adminRepository),
    deleteUserUseCase: DeleteUserUseCase(_adminRepository),
    blockUserUseCase: BlockUserUseCase(_adminRepository),
    getAdminActivityUseCase: GetAdminActivityUseCase(_adminRepository),
    getLogementsUseCase: GetLogementsUseCase(_adminRepository),
    updateLogementUseCase: UpdateLogementUseCase(_adminRepository),
    deleteLogementUseCase: DeleteLogementUseCase(_adminRepository),
    getConversationsUseCase: GetConversationsUseCase(_adminRepository),
    getReportsUseCase: GetReportsUseCase(_adminRepository),
    resolveReportUseCase: ResolveReportUseCase(_adminRepository),
    closeReportUseCase: CloseReportUseCase(_adminRepository),
    getReviewsUseCase: GetReviewsUseCase(_adminRepository),
    deleteReviewUseCase: DeleteReviewUseCase(_adminRepository),
    getColocationRequestsUseCase: GetColocationRequestsUseCase(
      _adminRepository,
    ),
    deleteColocationRequestUseCase: DeleteColocationRequestUseCase(
      _adminRepository,
    ),
  );
}

class AuthDI {
  const AuthDI._({
    required this.signInUseCase,
    required this.clearSessionUseCase,
  });

  final SignInUseCase signInUseCase;
  final ClearSessionUseCase clearSessionUseCase;
}

class AdminDI {
  const AdminDI._({
    required this.adminLoginUseCase,
    required this.getAdminDashboardUseCase,
    required this.getAdminAccessProfileUseCase,
    required this.canManageAdminUseCase,
    required this.canManageUsersUseCase,
    required this.canManageConversationsUseCase,
    required this.canViewAuditLogsUseCase,
    required this.canManageZoneResourceUseCase,
    required this.approveLogementUseCase,
    required this.rejectLogementUseCase,
    required this.createStudentUseCase,
    required this.createOwnerUseCase,
    required this.createAdminUseCase,
    required this.getUsersUseCase,
    required this.getUserUseCase,
    required this.updateUserUseCase,
    required this.deleteUserUseCase,
    required this.blockUserUseCase,
    required this.getAdminActivityUseCase,
    required this.getLogementsUseCase,
    required this.updateLogementUseCase,
    required this.deleteLogementUseCase,
    required this.getConversationsUseCase,
    required this.getReportsUseCase,
    required this.resolveReportUseCase,
    required this.closeReportUseCase,
    required this.getReviewsUseCase,
    required this.deleteReviewUseCase,
    required this.getColocationRequestsUseCase,
    required this.deleteColocationRequestUseCase,
  });

  final AdminLoginUseCase adminLoginUseCase;
  final GetAdminDashboardUseCase getAdminDashboardUseCase;
  final GetAdminAccessProfileUseCase getAdminAccessProfileUseCase;
  final CanManageAdminUseCase canManageAdminUseCase;
  final CanManageUsersUseCase canManageUsersUseCase;
  final CanManageConversationsUseCase canManageConversationsUseCase;
  final CanViewAuditLogsUseCase canViewAuditLogsUseCase;
  final CanManageZoneResourceUseCase canManageZoneResourceUseCase;
  final ApproveLogementUseCase approveLogementUseCase;
  final RejectLogementUseCase rejectLogementUseCase;
  final CreateStudentUseCase createStudentUseCase;
  final CreateOwnerUseCase createOwnerUseCase;
  final CreateAdminUseCase createAdminUseCase;
  final GetUsersUseCase getUsersUseCase;
  final GetUserUseCase getUserUseCase;
  final UpdateUserUseCase updateUserUseCase;
  final DeleteUserUseCase deleteUserUseCase;
  final BlockUserUseCase blockUserUseCase;
  final GetAdminActivityUseCase getAdminActivityUseCase;
  final GetLogementsUseCase getLogementsUseCase;
  final UpdateLogementUseCase updateLogementUseCase;
  final DeleteLogementUseCase deleteLogementUseCase;
  final GetConversationsUseCase getConversationsUseCase;
  final GetReportsUseCase getReportsUseCase;
  final ResolveReportUseCase resolveReportUseCase;
  final CloseReportUseCase closeReportUseCase;
  final GetReviewsUseCase getReviewsUseCase;
  final DeleteReviewUseCase deleteReviewUseCase;
  final GetColocationRequestsUseCase getColocationRequestsUseCase;
  final DeleteColocationRequestUseCase deleteColocationRequestUseCase;
}
