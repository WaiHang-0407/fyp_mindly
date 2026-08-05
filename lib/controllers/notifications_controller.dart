import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/notifications_service.dart';

class NotificationsController extends ChangeNotifier {
  NotificationsController({NotificationsService? notificationsService})
    : _notificationsService = notificationsService ?? NotificationsService();

  final NotificationsService _notificationsService;

  bool _isSending = false;
  String? _errorMessage;

  bool get isSending => _isSending;
  String? get errorMessage => _errorMessage;

  Future<int?> send({
    required List<String> userIds,
    required String title,
    required String body,
  }) async {
    _isSending = true;
    _errorMessage = null;
    notifyListeners();

    try {
      return await _notificationsService.sendToUsers(
        userIds: userIds,
        title: title,
        body: body,
      );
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
