//ProtectedRoute vérifie si l’utilisateur est connecté avant d’accéder à une page, sinon il le redirige vers login

import 'package:smartstay/admin/data/repositories/api_admin_auth_repository.dart';
import 'package:smartstay/admin/data/repositories/api_admin_management_repository.dart';
import 'package:smartstay/admin/domain/usecases/admin_login_usecase.dart';
import 'package:smartstay/admin/domain/usecases/approve_logement_usecase.dart';
import 'package:smartstay/admin/domain/usecases/approve_colocation_request_usecase.dart';
import 'package:smartstay/admin/domain/usecases/approve_logement_delete_request_usecase.dart';
import 'package:smartstay/admin/domain/usecases/approve_logement_update_request_usecase.dart';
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
import 'package:smartstay/admin/domain/usecases/delete_colocation_post_usecase.dart';
import 'package:smartstay/admin/domain/usecases/delete_logement_usecase.dart';
import 'package:smartstay/admin/domain/usecases/delete_review_usecase.dart';
import 'package:smartstay/admin/domain/usecases/delete_user_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_admin_activity_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_admin_access_profile_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_admin_dashboard_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_colocation_requests_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_conversations_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_logements_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_logement_delete_requests_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_logement_update_requests_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_reports_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_reviews_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_user_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_users_usecase.dart';
import 'package:smartstay/admin/domain/usecases/reject_logement_usecase.dart';
import 'package:smartstay/admin/domain/usecases/reject_colocation_request_usecase.dart';
import 'package:smartstay/admin/domain/usecases/reject_logement_delete_request_usecase.dart';
import 'package:smartstay/admin/domain/usecases/reject_logement_update_request_usecase.dart';
import 'package:smartstay/admin/domain/usecases/resolve_report_usecase.dart';
import 'package:smartstay/admin/domain/usecases/update_logement_usecase.dart';
import 'package:smartstay/admin/domain/usecases/update_colocation_post_usecase.dart';
import 'package:smartstay/admin/domain/usecases/update_user_usecase.dart';
import 'package:smartstay/services/auth/api_auth_repository.dart';
import 'package:smartstay/model/auth/domain/usecases/clear_session_use_case.dart';
import 'package:smartstay/model/auth/domain/usecases/get_saved_session_use_case.dart';
import 'package:smartstay/model/auth/domain/usecases/register_use_case.dart';
import 'package:smartstay/model/auth/domain/usecases/reset_password_use_case.dart';
import 'package:smartstay/model/auth/domain/usecases/restore_session_use_case.dart';
import 'package:smartstay/model/auth/domain/usecases/send_reset_code_use_case.dart';
import 'package:smartstay/model/auth/domain/usecases/sign_in_use_case.dart';
import 'package:smartstay/model/auth/domain/usecases/verify_reset_code_use_case.dart';
import 'package:smartstay/services/logement/api_owner_listing_repository.dart';
import 'package:smartstay/model/logement/domain/usecases/fetch_my_listings_use_case.dart';
import 'package:smartstay/model/logement/domain/usecases/create_owner_listing_use_case.dart';
import 'package:smartstay/model/logement/domain/usecases/property_usecases.dart';
import 'package:smartstay/model/logement/domain/usecases/request_delete_listing_use_case.dart';
import 'package:smartstay/model/logement/domain/usecases/update_owner_listing_use_case.dart';
import 'package:smartstay/services/profile/api_account_repository.dart';
import 'package:smartstay/model/profile/domain/usecases/change_password_use_case.dart';
import 'package:smartstay/model/profile/domain/usecases/fetch_my_profile_use_case.dart';
import 'package:smartstay/model/profile/domain/usecases/update_my_profile_use_case.dart';
import 'package:smartstay/model/profile/domain/usecases/upload_profile_photo_use_case.dart';
import 'package:smartstay/model/reservations/domain/usecases/create_reservation_use_case.dart';
import 'package:smartstay/model/reservations/domain/usecases/fetch_reservations_use_case.dart';
import 'package:smartstay/model/reservations/domain/usecases/manage_reservation_use_case.dart';
import 'package:smartstay/model/chat/domain/usecases/chat_usecases.dart';
import 'package:smartstay/model/notification/domain/usecases/notification_usecases.dart';
import 'package:smartstay/model/colocation/domain/usecases/contact_colocation_post_use_case.dart';
import 'package:smartstay/model/colocation/domain/usecases/delete_colocation_post_use_case.dart';
import 'package:smartstay/model/colocation/domain/usecases/fetch_colocation_post_details_use_case.dart';
import 'package:smartstay/model/colocation/domain/usecases/fetch_colocation_posts_use_case.dart';
import 'package:smartstay/model/colocation/domain/usecases/fetch_my_colocation_posts_use_case.dart';
import 'package:smartstay/model/colocation/domain/usecases/fetch_roommate_chat_messages_use_case.dart';
import 'package:smartstay/model/colocation/domain/usecases/fetch_roommate_chats_use_case.dart';
import 'package:smartstay/model/colocation/domain/usecases/publish_colocation_post_use_case.dart';
import 'package:smartstay/model/colocation/domain/usecases/send_roommate_message_use_case.dart';
import 'package:smartstay/model/colocation/domain/usecases/update_colocation_post_use_case.dart';
import 'package:smartstay/model/colocation/domain/usecases/manage_roommate_chat_usecases.dart';
import 'package:smartstay/services/colocation/api_colocation_repository.dart';
import 'package:smartstay/model/colocation/domain/repositories/colocation_repository.dart';
import 'package:smartstay/services/chat/api_chat_repository.dart';
import 'package:smartstay/services/notification/api_notification_repository.dart';
import 'package:smartstay/services/logement/api_property_repository.dart';
import 'package:smartstay/services/reservations/api_reservation_repository.dart';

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
  late final ColocationRepository _colocationRepository =
      ApiColocationRepository(authRepository: _authRepository);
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
  ColocationRepository get colocationRepository => _colocationRepository;

  late final OwnerListingDI ownerListing = OwnerListingDI._(
    createOwnerListingUseCase: CreateOwnerListingUseCase(
      _ownerListingRepository,
    ),
    fetchMyListingsUseCase: FetchMyListingsUseCase(_ownerListingRepository),
    updateOwnerListingUseCase: UpdateOwnerListingUseCase(
      _ownerListingRepository,
    ),
    requestDeleteListingUseCase: RequestDeleteListingUseCase(
      _ownerListingRepository,
    ),
  );

  late final AuthDI auth = AuthDI._(
    signInUseCase: SignInUseCase(_authRepository),
    clearSessionUseCase: ClearSessionUseCase(_authRepository),
    getSavedSessionUseCase: GetSavedSessionUseCase(_authRepository),
    restoreSessionUseCase: RestoreSessionUseCase(_authRepository),
    registerUseCase: RegisterUseCase(_authRepository),
    sendResetCodeUseCase: SendResetCodeUseCase(_authRepository),
    verifyResetCodeUseCase: VerifyResetCodeUseCase(_authRepository),
    resetPasswordUseCase: ResetPasswordUseCase(_authRepository),
  );
  late final ProfileDI profile = ProfileDI._(
    fetchMyProfileUseCase: FetchMyProfileUseCase(_accountRepository),
    updateMyProfileUseCase: UpdateMyProfileUseCase(_accountRepository),
    changePasswordUseCase: ChangePasswordUseCase(_accountRepository),
    uploadProfilePhotoUseCase: UploadProfilePhotoUseCase(_accountRepository),
  );
  late final ReservationDI reservations = ReservationDI._(
    fetchReservationsUseCase: FetchReservationsUseCase(_reservationRepository),
    createReservationUseCase: CreateReservationUseCase(_reservationRepository),
    manageReservationUseCase: ManageReservationUseCase(_reservationRepository),
  );
  late final ColocationDI colocation = ColocationDI._(
    fetchColocationPostsUseCase: FetchColocationPostsUseCase(
      _colocationRepository,
    ),
    fetchColocationPostDetailsUseCase: FetchColocationPostDetailsUseCase(
      _colocationRepository,
    ),
    fetchMyColocationPostsUseCase: FetchMyColocationPostsUseCase(
      _colocationRepository,
    ),
    publishColocationPostUseCase: PublishColocationPostUseCase(
      _colocationRepository,
    ),
    updateColocationPostUseCase: UpdateColocationPostUseCase(
      _colocationRepository,
    ),
    deleteColocationPostUseCase: DeleteColocationPostUseCase(
      _colocationRepository,
    ),
    contactColocationPostUseCase: ContactColocationPostUseCase(
      _colocationRepository,
    ),
    contactRoommateByUserIdUseCase: ContactRoommateByUserIdUseCase(
      _colocationRepository,
    ),
    fetchRoommateChatsUseCase: FetchRoommateChatsUseCase(_colocationRepository),
    fetchRoommateChatMessagesUseCase: FetchRoommateChatMessagesUseCase(
      _colocationRepository,
    ),
    sendRoommateMessageUseCase: SendRoommateMessageUseCase(
      _colocationRepository,
    ),
    acceptRoommateChatRequestUseCase: AcceptRoommateChatRequestUseCase(
      _colocationRepository,
    ),
    rejectRoommateChatRequestUseCase: RejectRoommateChatRequestUseCase(
      _colocationRepository,
    ),
    markRoommateMessagesReadUseCase: MarkRoommateMessagesReadUseCase(
      _colocationRepository,
    ),
    deleteRoommateChatMessageUseCase: DeleteRoommateChatMessageUseCase(
      _colocationRepository,
    ),
    blockRoommateChatUseCase: BlockRoommateChatUseCase(_colocationRepository),
    unblockRoommateChatUseCase: UnblockRoommateChatUseCase(
      _colocationRepository,
    ),
  );
  late final ChatDI chat = ChatDI._(
    fetchConversationsUseCase: FetchConversationsUseCase(_chatRepository),
    fetchConversationUseCase: FetchConversationUseCase(_chatRepository),
    fetchMessagesUseCase: FetchMessagesUseCase(_chatRepository),
    markAllMessagesReadUseCase: MarkAllMessagesReadUseCase(_chatRepository),
    sendMessageUseCase: SendMessageUseCase(_chatRepository),
    sendImageMessageUseCase: SendImageMessageUseCase(_chatRepository),
    acceptContactRequestUseCase: AcceptContactRequestUseCase(_chatRepository),
    rejectContactRequestUseCase: RejectContactRequestUseCase(_chatRepository),
    blockConversationUseCase: BlockConversationUseCase(_chatRepository),
    unblockConversationUseCase: UnblockConversationUseCase(_chatRepository),
    deleteMessageUseCase: DeleteMessageUseCase(_chatRepository),
    createOrGetConversationUseCase: CreateOrGetConversationUseCase(
      _chatRepository,
    ),
    fetchPublicProfileByUserIdUseCase: FetchPublicProfileByUserIdUseCase(
      _chatRepository,
    ),
    fetchUserReviewsUseCase: FetchUserReviewsUseCase(_chatRepository),
    fetchMyUserReviewUseCase: FetchMyUserReviewUseCase(_chatRepository),
    createUserReviewUseCase: CreateUserReviewUseCase(_chatRepository),
    updateUserReviewUseCase: UpdateUserReviewUseCase(_chatRepository),
  );

  late final NotificationDI notification = NotificationDI._(
    unreadCountUseCase: GetNotificationUnreadCountUseCase(
      _notificationRepository,
    ),
    listNotificationsUseCase: ListNotificationsUseCase(
      _notificationRepository,
    ), //Récupérer la liste des notifications de l’utilisateur
    markAsReadUseCase: MarkNotificationAsReadUseCase(
      _notificationRepository,
    ), //Marquer une notification comme lue
    markAllAsReadUseCase: MarkAllNotificationsAsReadUseCase(
      _notificationRepository,
    ),
    registerTokenUseCase: RegisterNotificationTokenUseCase(
      _notificationRepository,
    ),
    unregisterTokenUseCase: UnregisterNotificationTokenUseCase(
      _notificationRepository,
    ),
  );

  late final PropertyDI property = PropertyDI._(
    fetchPropertiesUseCase: FetchPropertiesUseCase(_propertyRepository),
    toggleFavoriteUseCase: ToggleFavoriteUseCase(_propertyRepository),
    fetchPropertyByIdUseCase: FetchPropertyByIdUseCase(_propertyRepository),
    fetchPropertyReviewsUseCase: FetchPropertyReviewsUseCase(
      _propertyRepository,
    ),
    fetchMyPropertyReviewUseCase: FetchMyPropertyReviewUseCase(
      _propertyRepository,
    ),
    createPropertyReviewUseCase: CreatePropertyReviewUseCase(
      _propertyRepository,
    ),
    updatePropertyReviewUseCase: UpdatePropertyReviewUseCase(
      _propertyRepository,
    ),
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
    getLogementUpdateRequestsUseCase: GetLogementUpdateRequestsUseCase(
      _adminRepository,
    ),
    getLogementDeleteRequestsUseCase: GetLogementDeleteRequestsUseCase(
      _adminRepository,
    ),
    updateLogementUseCase: UpdateLogementUseCase(_adminRepository),
    deleteLogementUseCase: DeleteLogementUseCase(_adminRepository),
    approveLogementDeleteRequestUseCase: ApproveLogementDeleteRequestUseCase(
      _adminRepository,
    ),
    approveLogementUpdateRequestUseCase: ApproveLogementUpdateRequestUseCase(
      _adminRepository,
    ),
    rejectLogementDeleteRequestUseCase: RejectLogementDeleteRequestUseCase(
      _adminRepository,
    ),
    rejectLogementUpdateRequestUseCase: RejectLogementUpdateRequestUseCase(
      _adminRepository,
    ),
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
    updateAdminColocationPostUseCase: UpdateAdminColocationPostUseCase(
      _adminRepository,
    ),
    deleteAdminColocationPostUseCase: DeleteAdminColocationPostUseCase(
      _adminRepository,
    ),
    approveColocationRequestUseCase: ApproveColocationRequestUseCase(
      _adminRepository,
    ),
    rejectColocationRequestUseCase: RejectColocationRequestUseCase(
      _adminRepository,
    ),
  );
}

class AuthDI {
  //regroupe tous les cas d’utilisation liés à l’authentification, comme la connexion, l’inscription, la gestion de session et la réinitialisation du mot de passe. Elle permet de centraliser ces fonctionnalités et de les injecter facilement dans les widgets qui en ont besoin.
  const AuthDI._({
    required this.signInUseCase,
    required this.clearSessionUseCase,
    required this.getSavedSessionUseCase,
    required this.restoreSessionUseCase,
    required this.registerUseCase,
    required this.sendResetCodeUseCase,
    required this.verifyResetCodeUseCase,
    required this.resetPasswordUseCase,
  });

  final SignInUseCase signInUseCase;
  final ClearSessionUseCase clearSessionUseCase;
  final GetSavedSessionUseCase getSavedSessionUseCase;
  final RestoreSessionUseCase restoreSessionUseCase;
  final RegisterUseCase registerUseCase;
  final SendResetCodeUseCase sendResetCodeUseCase;
  final VerifyResetCodeUseCase verifyResetCodeUseCase;
  final ResetPasswordUseCase resetPasswordUseCase;
}

class ProfileDI {
  const ProfileDI._({
    //regroupe tous les cas d’utilisation liés au profil de l’utilisateur, comme la récupération des informations du profil, la mise à jour du profil, le changement de mot de passe et l’upload de la photo de profil. Elle permet de centraliser ces fonctionnalités et de les injecter facilement dans les widgets qui en ont besoin.
    required this.fetchMyProfileUseCase,
    required this.updateMyProfileUseCase,
    required this.changePasswordUseCase,
    required this.uploadProfilePhotoUseCase,
  });

  final FetchMyProfileUseCase fetchMyProfileUseCase;
  final UpdateMyProfileUseCase updateMyProfileUseCase;
  final ChangePasswordUseCase changePasswordUseCase;
  final UploadProfilePhotoUseCase uploadProfilePhotoUseCase;
}

class ReservationDI {
  //regroupe tous les cas d’utilisation liés aux réservations, comme la récupération de la liste des réservations, la création d’une nouvelle réservation et la gestion des réservations existantes. Elle permet de centraliser ces fonctionnalités et de les injecter facilement dans les widgets qui en ont besoin.
  const ReservationDI._({
    required this.fetchReservationsUseCase,
    required this.createReservationUseCase,
    required this.manageReservationUseCase,
  });

  final FetchReservationsUseCase fetchReservationsUseCase;
  final CreateReservationUseCase createReservationUseCase;
  final ManageReservationUseCase manageReservationUseCase;
}

class ColocationDI {
  // regroupe tous les cas d’utilisation liés à la colocation, comme la gestion des annonces, des contacts et des chats entre colocataires. Elle permet de centraliser ces fonctionnalités et de les injecter facilement dans les widgets qui en ont besoin.
  const ColocationDI._({
    required this.fetchColocationPostsUseCase,
    required this.fetchColocationPostDetailsUseCase,
    required this.fetchMyColocationPostsUseCase,
    required this.publishColocationPostUseCase,
    required this.updateColocationPostUseCase,
    required this.deleteColocationPostUseCase,
    required this.contactColocationPostUseCase,
    required this.contactRoommateByUserIdUseCase,
    required this.fetchRoommateChatsUseCase,
    required this.fetchRoommateChatMessagesUseCase,
    required this.sendRoommateMessageUseCase,
    required this.acceptRoommateChatRequestUseCase,
    required this.rejectRoommateChatRequestUseCase,
    required this.markRoommateMessagesReadUseCase,
    required this.deleteRoommateChatMessageUseCase,
    required this.blockRoommateChatUseCase,
    required this.unblockRoommateChatUseCase,
  });

  final FetchColocationPostsUseCase fetchColocationPostsUseCase;
  final FetchColocationPostDetailsUseCase fetchColocationPostDetailsUseCase;
  final FetchMyColocationPostsUseCase fetchMyColocationPostsUseCase;
  final PublishColocationPostUseCase publishColocationPostUseCase;
  final UpdateColocationPostUseCase updateColocationPostUseCase;
  final DeleteColocationPostUseCase deleteColocationPostUseCase;
  final ContactColocationPostUseCase contactColocationPostUseCase;
  final ContactRoommateByUserIdUseCase contactRoommateByUserIdUseCase;
  final FetchRoommateChatsUseCase fetchRoommateChatsUseCase;
  final FetchRoommateChatMessagesUseCase fetchRoommateChatMessagesUseCase;
  final SendRoommateMessageUseCase sendRoommateMessageUseCase;
  final AcceptRoommateChatRequestUseCase acceptRoommateChatRequestUseCase;
  final RejectRoommateChatRequestUseCase rejectRoommateChatRequestUseCase;
  final MarkRoommateMessagesReadUseCase markRoommateMessagesReadUseCase;
  final DeleteRoommateChatMessageUseCase deleteRoommateChatMessageUseCase;
  final BlockRoommateChatUseCase blockRoommateChatUseCase;
  final UnblockRoommateChatUseCase unblockRoommateChatUseCase;
}

class AdminDI {
  //regroupe tous les cas d’utilisation liés à l’administration de la plateforme, comme la gestion des utilisateurs, des annonces, des rapports et des activités administratives. Elle permet de centraliser ces fonctionnalités et de les injecter facilement dans les widgets qui en ont besoin.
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
    required this.getLogementUpdateRequestsUseCase,
    required this.getLogementDeleteRequestsUseCase,
    required this.updateLogementUseCase,
    required this.deleteLogementUseCase,
    required this.approveLogementDeleteRequestUseCase,
    required this.approveLogementUpdateRequestUseCase,
    required this.rejectLogementDeleteRequestUseCase,
    required this.rejectLogementUpdateRequestUseCase,
    required this.getConversationsUseCase,
    required this.getReportsUseCase,
    required this.resolveReportUseCase,
    required this.closeReportUseCase,
    required this.getReviewsUseCase,
    required this.deleteReviewUseCase,
    required this.getColocationRequestsUseCase,
    required this.deleteColocationRequestUseCase,
    required this.updateAdminColocationPostUseCase,
    required this.deleteAdminColocationPostUseCase,
    required this.approveColocationRequestUseCase,
    required this.rejectColocationRequestUseCase,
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
  final GetLogementUpdateRequestsUseCase getLogementUpdateRequestsUseCase;
  final GetLogementDeleteRequestsUseCase getLogementDeleteRequestsUseCase;
  final UpdateLogementUseCase updateLogementUseCase;
  final DeleteLogementUseCase deleteLogementUseCase;
  final ApproveLogementDeleteRequestUseCase approveLogementDeleteRequestUseCase;
  final ApproveLogementUpdateRequestUseCase approveLogementUpdateRequestUseCase;
  final RejectLogementDeleteRequestUseCase rejectLogementDeleteRequestUseCase;
  final RejectLogementUpdateRequestUseCase rejectLogementUpdateRequestUseCase;
  final GetConversationsUseCase getConversationsUseCase;
  final GetReportsUseCase getReportsUseCase;
  final ResolveReportUseCase resolveReportUseCase;
  final CloseReportUseCase closeReportUseCase;
  final GetReviewsUseCase getReviewsUseCase;
  final DeleteReviewUseCase deleteReviewUseCase;
  final GetColocationRequestsUseCase getColocationRequestsUseCase;
  final DeleteColocationRequestUseCase deleteColocationRequestUseCase;
  final UpdateAdminColocationPostUseCase updateAdminColocationPostUseCase;
  final DeleteAdminColocationPostUseCase deleteAdminColocationPostUseCase;
  final ApproveColocationRequestUseCase approveColocationRequestUseCase;
  final RejectColocationRequestUseCase rejectColocationRequestUseCase;
}

class OwnerListingDI {
  //regroupe tous les cas d’utilisation liés à la gestion des annonces par les propriétaires, comme la création, la mise à jour, la suppression et la demande de suppression d’une annonce. Elle permet de centraliser ces fonctionnalités et de les injecter facilement dans les widgets qui en ont besoin.
  const OwnerListingDI._({
    required this.createOwnerListingUseCase,
    required this.fetchMyListingsUseCase,
    required this.updateOwnerListingUseCase,
    required this.requestDeleteListingUseCase,
  });

  final CreateOwnerListingUseCase createOwnerListingUseCase;
  final FetchMyListingsUseCase fetchMyListingsUseCase;
  final UpdateOwnerListingUseCase updateOwnerListingUseCase;
  final RequestDeleteListingUseCase requestDeleteListingUseCase;
}

class ChatDI {
  //regroupe tous les cas d’utilisation liés au chat, comme la gestion des conversations, des messages, des demandes de contact et des profils publics. Elle permet de centraliser ces fonctionnalités et de les injecter facilement dans les widgets qui en ont besoin.
  const ChatDI._({
    required this.fetchConversationsUseCase,
    required this.fetchConversationUseCase,
    required this.fetchMessagesUseCase,
    required this.markAllMessagesReadUseCase,
    required this.sendMessageUseCase,
    required this.sendImageMessageUseCase,
    required this.acceptContactRequestUseCase,
    required this.rejectContactRequestUseCase,
    required this.blockConversationUseCase,
    required this.unblockConversationUseCase,
    required this.deleteMessageUseCase,
    required this.createOrGetConversationUseCase,
    required this.fetchPublicProfileByUserIdUseCase,
    required this.fetchUserReviewsUseCase,
    required this.fetchMyUserReviewUseCase,
    required this.createUserReviewUseCase,
    required this.updateUserReviewUseCase,
  });

  final FetchConversationsUseCase fetchConversationsUseCase;
  final FetchConversationUseCase fetchConversationUseCase;
  final FetchMessagesUseCase fetchMessagesUseCase;
  final MarkAllMessagesReadUseCase markAllMessagesReadUseCase;
  final SendMessageUseCase sendMessageUseCase;
  final SendImageMessageUseCase sendImageMessageUseCase;
  final AcceptContactRequestUseCase acceptContactRequestUseCase;
  final RejectContactRequestUseCase rejectContactRequestUseCase;
  final BlockConversationUseCase blockConversationUseCase;
  final UnblockConversationUseCase unblockConversationUseCase;
  final DeleteMessageUseCase deleteMessageUseCase;
  final CreateOrGetConversationUseCase createOrGetConversationUseCase;
  final FetchPublicProfileByUserIdUseCase fetchPublicProfileByUserIdUseCase;
  final FetchUserReviewsUseCase fetchUserReviewsUseCase;
  final FetchMyUserReviewUseCase fetchMyUserReviewUseCase;
  final CreateUserReviewUseCase createUserReviewUseCase;
  final UpdateUserReviewUseCase updateUserReviewUseCase;
}

class NotificationDI {
  //classe regroupe tous les cas d’utilisation liés aux notifications, comme la récupération du nombre de notifications non lues, la liste des notifications, la gestion de la lecture des notifications et l’enregistrement des tokens de notification. Elle permet de centraliser ces fonctionnalités et de les injecter facilement dans les widgets qui en ont besoin.
  const NotificationDI._({
    required this.unreadCountUseCase,
    required this.listNotificationsUseCase,
    required this.markAsReadUseCase,
    required this.markAllAsReadUseCase,
    required this.registerTokenUseCase,
    required this.unregisterTokenUseCase,
  });

  final GetNotificationUnreadCountUseCase unreadCountUseCase;
  final ListNotificationsUseCase listNotificationsUseCase;
  final MarkNotificationAsReadUseCase markAsReadUseCase;
  final MarkAllNotificationsAsReadUseCase markAllAsReadUseCase;
  final RegisterNotificationTokenUseCase registerTokenUseCase;
  final UnregisterNotificationTokenUseCase unregisterTokenUseCase;
}

class PropertyDI {
  //Cette classe regroupe tous les cas d’utilisation liés aux propriétés, comme la récupération de la liste des propriétés, la gestion des favoris et la consultation des avis sur les propriétés. Elle permet de centraliser ces fonctionnalités et de les injecter facilement dans les widgets qui en ont besoin.
  const PropertyDI._({
    required this.fetchPropertiesUseCase,
    required this.toggleFavoriteUseCase,
    required this.fetchPropertyByIdUseCase,
    required this.fetchPropertyReviewsUseCase,
    required this.fetchMyPropertyReviewUseCase,
    required this.createPropertyReviewUseCase,
    required this.updatePropertyReviewUseCase,
  });

  final FetchPropertiesUseCase fetchPropertiesUseCase;
  final ToggleFavoriteUseCase toggleFavoriteUseCase;
  final FetchPropertyByIdUseCase fetchPropertyByIdUseCase;
  final FetchPropertyReviewsUseCase fetchPropertyReviewsUseCase;
  final FetchMyPropertyReviewUseCase fetchMyPropertyReviewUseCase;
  final CreatePropertyReviewUseCase createPropertyReviewUseCase;
  final UpdatePropertyReviewUseCase updatePropertyReviewUseCase;
}
