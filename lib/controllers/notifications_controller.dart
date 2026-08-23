import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/admin_activity_logs_service.dart';
import '../services/notifications_service.dart';

class NotificationsController extends ChangeNotifier {
  NotificationsController({
    NotificationsService? notificationsService,
    AdminActivityLogsService? adminActivityLogsService,
  }) : _notificationsService = notificationsService ?? NotificationsService(),
       _adminActivityLogsService =
           adminActivityLogsService ?? AdminActivityLogsService();

  final NotificationsService _notificationsService;
  final AdminActivityLogsService _adminActivityLogsService;

  bool _isSending = false;
  String? _errorMessage;

  bool get isSending => _isSending;
  String? get errorMessage => _errorMessage;

  /// [mode] identifies how recipients were targeted (e.g. 'user', 'role',
  /// 'activity', 'all') purely for the activity log entry — it has no effect
  /// on delivery, which already happened via [userIds].
  Future<int?> send({
    required List<String> userIds,
    required String title,
    required String body,
    required String mode,
  }) async {
    _isSending = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final sentCount = await _notificationsService.sendToUsers(
        userIds: userIds,
        title: title,
        body: body,
      );
      await _adminActivityLogsService.log(
        action: 'notification_sent_to_$mode',
        targetType: 'notification',
      );
      return sentCount;
    } on PostgrestException catch (error) {
      _errorMessage = 'Unable to send notification: ${error.message}';
      return null;
    } catch (error) {
      _errorMessage = 'Unable to send notification: $error';
      return null;
    } finally {
      _isSending = false;
      notifyListeners();
    }
  }
}
