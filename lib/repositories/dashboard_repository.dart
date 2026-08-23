import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/database_tables.dart';

class DashboardRepository {
  DashboardRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<int> countUsers() async {
    final rows =
        (await _client
                .from(DatabaseTables.users)
                .select('id')
                .neq('role', 'admin'))
            .cast<Map<String, dynamic>>();
    return rows.length;
  }

  Future<int> countPendingReports() async {
    final rows =
        (await _client
                .from(DatabaseTables.reports)
                .select('id')
                .eq('status', 'pending'))
            .cast<Map<String, dynamic>>();
    return rows.length;
  }

  Future<int> countActivities() async {
    final rows =
        (await _client
                .from(DatabaseTables.activities)
                .select('id')
                .eq('is_deleted', false))
            .cast<Map<String, dynamic>>();
    return rows.length;
  }

  Future<int> countChatSessions() async {
    final rows = (await _client.from(DatabaseTables.chatSessions).select('id'))
        .cast<Map<String, dynamic>>();
    return rows.length;
  }
}
