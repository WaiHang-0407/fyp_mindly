import '../repositories/notifications_repository.dart';

class NotificationsService {
  NotificationsService({NotificationsRepository? notificationsRepository})
    : _notificationsRepository =
          notificationsRepository ?? NotificationsRepository();

  final NotificationsRepository _notificationsRepository;

  Future<int> sendToUsers({
    required List<String> userIds,
    required String title,
    required String body,
  }) {
    return _notificationsRepository.sendToUsers(
      userIds: userIds,
      title: title,
      body: body,
    );
  }
}
