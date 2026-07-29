import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/notification_item.dart';
import '../repositories/notifications_table_repository.dart';
import '../services/push_notification_service.dart';

/// Single app-wide instance so every screen's notification bell shares the
/// same list/unread-count and realtime subscription instead of each tab
/// opening its own channel.
class NotificationController extends ChangeNotifier {
  NotificationController._internal();

  static final NotificationController instance =
      NotificationController._internal();

  final NotificationsTableRepository _repo = NotificationsTableRepository();

  List<NotificationItem> notifications = [];
  bool isLoading = false;
  bool _started = false;
  RealtimeChannel? _channel;

  int get unreadCount => notifications.where((n) => !n.isRead).length;

  String? get _uid => Supabase.instance.client.auth.currentUser?.id;

  /// Safe to call from every screen that shows the bell; only does real work
  /// once per app session.
  void ensureStarted() {
    if (_started) return;
    _started = true;
    load();
    _subscribe();
    PushNotificationService.instance.registerTokenForCurrentUser();
  }

  Future<void> load() async {
    final userId = _uid;
    if (userId == null) return;

    isLoading = true;
    notifyListeners();

    try {
      notifications = await _repo.getForUser(userId);
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  void _subscribe() {
    final userId = _uid;
    if (userId == null || _channel != null) return;

    _channel = _repo.subscribeToNewNotifications(
      userId: userId,
      onInsert: (notification) {
        notifications.insert(0, notification);
        notifyListeners();
      },
    );
  }

  Future<void> markAsRead(NotificationItem notification) async {
    if (notification.isRead) return;

    final index = notifications.indexWhere((n) => n.id == notification.id);
    if (index != -1) {
      notifications[index] = notification.copyWith(isRead: true);
      notifyListeners();
    }

    try {
      await _repo.markAsRead(notification.id);
    } catch (_) {
      if (index != -1) {
        notifications[index] = notification;
        notifyListeners();
      }
    }
  }

  Future<void> markAllAsRead() async {
    final userId = _uid;
    if (userId == null) return;

    final previous = notifications;
    notifications = notifications
        .map((n) => n.copyWith(isRead: true))
        .toList();
    notifyListeners();

    try {
      await _repo.markAllAsRead(userId);
    } catch (_) {
      notifications = previous;
      notifyListeners();
    }
  }

  /// Called on sign-out so the next signed-in user doesn't inherit a stale
  /// subscription/list.
  void reset() {
    _channel?.unsubscribe();
    _channel = null;
    _started = false;
    notifications = [];
    notifyListeners();
  }
}
