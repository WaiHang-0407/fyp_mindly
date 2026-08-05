import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/database_tables.dart';
import '../models/admin_notification.dart';

class NotificationsRepository {
  NotificationsRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  static const _batchSize = 300;

  Future<int> sendToUsers({
    required List<String> userIds,
    required String title,
    required String body,
  }) async {
    if (userIds.isEmpty) return 0;

    final drafts = [
      for (final userId in userIds)
        AdminNotificationDraft(userId: userId, title: title, body: body),
    ];

    for (var start = 0; start < drafts.length; start += _batchSize) {
      final end = (start + _batchSize < drafts.length)
          ? start + _batchSize
          : drafts.length;
      final chunk = [
        for (final draft in drafts.sublist(start, end)) draft.toCreateJson(),
      ];
      await _client.from(DatabaseTables.notifications).insert(chunk);
    }

    return drafts.length;
  }
}
