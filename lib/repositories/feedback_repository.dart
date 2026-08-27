import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/database_tables.dart';
import '../models/app_feedback.dart';

class FeedbackRepository {
  FeedbackRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<List<AppFeedback>> fetchFeedback({int limit = 200}) async {
    final rows = await _client
        .from(DatabaseTables.appFeedback)
        .select()
        .order('created_at', ascending: false)
        .limit(limit);

    final castRows = (rows as List).cast<Map<String, dynamic>>();
    final userIds = {
      for (final row in castRows)
        if (row['user_id'] != null) row['user_id'].toString(),
    };
    final names = await _fetchUserNames(userIds);

    return [
      for (final row in castRows)
        AppFeedback.fromJson(
          row,
          userName: names[row['user_id']?.toString()],
        ),
    ];
  }

  Future<Map<String, String>> _fetchUserNames(Set<String> userIds) async {
    if (userIds.isEmpty) return {};

    final rows = (await _client
            .from(DatabaseTables.patients)
            .select('id, name')
            .inFilter('id', userIds.toList()))
        .cast<Map<String, dynamic>>();

    return {
      for (final row in rows)
        if (row['id'] != null && row['name'] != null)
          row['id'].toString(): row['name'].toString(),
    };
  }
}
