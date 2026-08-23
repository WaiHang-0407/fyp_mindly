import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/database_tables.dart';
import '../models/daily_mood.dart';
import '../models/patient_activity_log_entry.dart';

class UserInsightsRepository {
  UserInsightsRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<List<DailyMood>> fetchMoods({
    required String patientId,
    required DateTime start,
    required DateTime end,
  }) async {
    final rows =
        (await _client
                .from(DatabaseTables.dailyMoods)
                .select('id, patient_id, mood, mood_date, created_at')
                .eq('patient_id', patientId)
                .gte('mood_date', _dateKey(start))
                .lte('mood_date', _dateKey(end))
                .order('mood_date'))
            .cast<Map<String, dynamic>>();

    return [for (final row in rows) DailyMood.fromJson(row)];
  }

  Future<List<PatientActivityLogEntry>> fetchRecentActivityLogs({
    required String patientId,
    int limit = 10,
  }) async {
    final rows =
        (await _client
                .from(DatabaseTables.userActivityLogs)
                .select('id, patient_id, action, target_type, created_at')
                .eq('patient_id', patientId)
                .order('created_at', ascending: false)
                .limit(limit))
            .cast<Map<String, dynamic>>();

    return [for (final row in rows) PatientActivityLogEntry.fromJson(row)];
  }

  Future<int> countActivityLogsSince({
    required String patientId,
    required DateTime since,
  }) async {
    final rows =
        (await _client
                .from(DatabaseTables.userActivityLogs)
                .select('id')
                .eq('patient_id', patientId)
                .gte('created_at', since.toUtc().toIso8601String()))
            .cast<Map<String, dynamic>>();

    return rows.length;
  }

  Future<int> countPosts(String patientId) async {
    final rows =
        (await _client
                .from(DatabaseTables.posts)
                .select('id')
                .eq('patient_id', patientId)
                .eq('is_deleted', false))
            .cast<Map<String, dynamic>>();

    return rows.length;
  }

  Future<int> countComments(String patientId) async {
    final rows =
        (await _client
                .from(DatabaseTables.comments)
                .select('id')
                .eq('patient_id', patientId)
                .eq('is_deleted', false))
            .cast<Map<String, dynamic>>();

    return rows.length;
  }

  Future<int> countActivitiesJoined(String patientId) async {
    final rows =
        (await _client
                .from(DatabaseTables.activityRegistrations)
                .select('id')
                .eq('patient_id', patientId)
                .eq('is_cancelled', false))
            .cast<Map<String, dynamic>>();

    return rows.length;
  }

  Future<int> countDailyActivitiesCompleted(String patientId) async {
    final rows =
        (await _client
                .from(DatabaseTables.userDailyActivities)
                .select('id')
                .eq('patient_id', patientId)
                .eq('is_completed', true))
            .cast<Map<String, dynamic>>();

    return rows.length;
  }

  String _dateKey(DateTime value) {
    final local = value.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '${local.year}-$month-$day';
  }
}
