import '../../domain/entities/app_notification.dart';
import '../../domain/repositories/notification_repository.dart';
import '../datasources/notification_remote_datasource.dart';

class NotificationRepositoryImpl implements NotificationRepository {
  NotificationRepositoryImpl(this._datasource);

  final NotificationRemoteDatasource _datasource;

  @override
  Stream<List<AppNotification>> watchMyNotifications(String playerId) =>
      _datasource.watchMyNotifications(playerId);

  @override
  Future<void> registerFcmToken(String playerId, String token) =>
      _datasource.registerFcmToken(playerId, token);

  @override
  Future<void> removeFcmToken(String playerId, String token) =>
      _datasource.removeFcmToken(playerId, token);
}
