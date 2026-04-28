import 'package:smartstay/model/notification/data/repositories/api_notification_repository.dart';
import 'package:smartstay/model/notification/domain/entities/notification_models.dart';

class GetNotificationUnreadCountUseCase {
  const GetNotificationUnreadCountUseCase(this._repository);
  final ApiNotificationRepository _repository;
  Future<int> call() => _repository.unreadCount();
}

class ListNotificationsUseCase {
  const ListNotificationsUseCase(this._repository);
  final ApiNotificationRepository _repository;
  Future<List<NotificationItem>> call({int pageSize = 40}) =>
      _repository.listNotifications(pageSize: pageSize);
}

class MarkNotificationAsReadUseCase {
  const MarkNotificationAsReadUseCase(this._repository);
  final ApiNotificationRepository _repository;
  Future<void> call(int id) => _repository.markAsRead(id);
}

class MarkAllNotificationsAsReadUseCase {
  const MarkAllNotificationsAsReadUseCase(this._repository);
  final ApiNotificationRepository _repository;
  Future<void> call() => _repository.markAllAsRead();
}

class RegisterNotificationTokenUseCase {
  const RegisterNotificationTokenUseCase(this._repository);
  final ApiNotificationRepository _repository;
  Future<void> call(String token) => _repository.registerDeviceToken(token);
}

class UnregisterNotificationTokenUseCase {
  const UnregisterNotificationTokenUseCase(this._repository);
  final ApiNotificationRepository _repository;
  Future<void> call(String token) => _repository.unregisterDeviceToken(token);
}
