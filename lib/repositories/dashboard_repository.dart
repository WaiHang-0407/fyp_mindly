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

  /// `listener.status` is 'available', 'unavailable', or 'suspended' — a
  /// listener only stops being "active" once an admin suspends them via
  /// `deactivate_listener`.
  Future<int> countActiveListeners() async {
    final rows =
        (await _client
                .from(DatabaseTables.listener)
                .select('id')
                .neq('status', 'suspended'))
            .cast<Map<String, dynamic>>();
    return rows.length;
  }

  Future<int> countPendingListenerApplications() async {
    final rows =
        (await _client
                .from(DatabaseTables.listenerApplications)
                .select('id')
                .eq('status', 'pending'))
            .cast<Map<String, dynamic>>();
    return rows.length;
  }

  Future<int> countPendingPostReports() => _countPendingReports('post_id');

  Future<int> countPendingCommentReports() =>
      _countPendingReports('comment_id');

  Future<int> countPendingUserReports() =>
      _countPendingReports('reported_user_id');

  Future<int> _countPendingReports(String targetColumn) async {
    final rows =
        (await _client
                .from(DatabaseTables.reports)
                .select('id')
                .eq('status', 'pending')
                .not(targetColumn, 'is', null))
            .cast<Map<String, dynamic>>();
    return rows.length;
  }

  Future<int> countArchivedPosts() => _countArchived(DatabaseTables.posts);

  Future<int> countArchivedComments() =>
      _countArchived(DatabaseTables.comments);

  Future<int> _countArchived(String table) async {
    final rows =
        (await _client.from(table).select('id').eq('is_archived', true))
            .cast<Map<String, dynamic>>();
    return rows.length;
  }
}
