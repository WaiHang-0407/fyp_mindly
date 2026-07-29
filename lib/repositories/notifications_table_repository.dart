import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/notification_item.dart';

class NotificationsTableRepository {
  final SupabaseClient supabase;

  NotificationsTableRepository({SupabaseClient? supabase})
    : supabase = supabase ?? Supabase.instance.client;

  Future<List<NotificationItem>> getForUser(
    String userId, {
    int limit = 50,
  }) async {
    try {
      final data = await supabase
          .from('notifications')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .limit(limit);

      return List<Map<String, dynamic>>.from(
        data,
      ).map(NotificationItem.fromMap).toList();
    } catch (e) {
      debugPrint('Get notifications error: $e');
      return [];
    }
  }

  Future<void> markAsRead(String notificationId) async {
    await supabase
        .from('notifications')
        .update({'is_read': true})
        .eq('id', notificationId);
  }

  Future<void> markAllAsRead(String userId) async {
    await supabase
        .from('notifications')
        .update({'is_read': true})
        .eq('user_id', userId)
        .eq('is_read', false);
  }

  RealtimeChannel subscribeToNewNotifications({
    required String userId,
    required void Function(NotificationItem notification) onInsert,
  }) {
    return supabase
        .channel('notifications_$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (payload) {
            onInsert(NotificationItem.fromMap(payload.newRecord));
          },
        )
        .subscribe();
  }
}
