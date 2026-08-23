import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/database_tables.dart';
import '../models/listener_application.dart';
import '../models/listener_profile.dart';
import '../models/listener_session.dart';

class ListenersRepository {
  ListenersRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<List<ListenerProfile>> fetchListeners() async {
    final listenerRows =
        (await _client
                .from(DatabaseTables.listener)
                .select(
                  'id, user_id, name, bio, introduction_message, rating, '
                  'total_sessions, total_reviews, status, profile_url, created_at, '
                  'deactivated_reason, deactivated_at',
                )
                .order('created_at', ascending: false))
            .cast<Map<String, dynamic>>();

    if (listenerRows.isEmpty) {
      return const [];
    }

    final userIds = <String>{
      for (final row in listenerRows)
        if (row['user_id'] != null) row['user_id'].toString(),
    };
    final patientsById = await _fetchPatients(userIds);

    final listenerIds = [for (final row in listenerRows) row['id'] as String];
    final statsById = await _fetchListenerStats(listenerIds);

    return [
      for (final row in listenerRows)
        ListenerProfile.fromRows(
          listener: row,
          patient: patientsById[row['user_id']?.toString()],
          stats: statsById[row['id'] as String],
        ),
    ];
  }

  // `listener.total_sessions` / `total_reviews` / `rating` are not kept in
  // sync by any trigger, so they can drift from the actual conversation
  // history. Compute the real numbers from `listener_conversation` instead,
  // which is the same source the session-history detail view reads from.
  Future<Map<String, ListenerStats>> _fetchListenerStats(
    List<String> listenerIds,
  ) async {
    if (listenerIds.isEmpty) {
      return {};
    }

    final rows =
        (await _client
                .from(DatabaseTables.listenerConversation)
                .select('listener_id, patient_rating')
                .inFilter('listener_id', listenerIds))
            .cast<Map<String, dynamic>>();

    final statsById = <String, ListenerStats>{};
    for (final row in rows) {
      final listenerId = row['listener_id']?.toString();
      if (listenerId == null) continue;

      final stats = statsById.putIfAbsent(listenerId, ListenerStats.new);
      stats.totalSessions += 1;

      final rating = row['patient_rating'] as int?;
      if (rating != null) {
        stats.totalReviews += 1;
        stats.ratingSum += rating;
      }
    }
    return statsById;
  }

  Future<List<ListenerSession>> fetchListenerSessions(String listenerId) async {
    final sessionRows =
        (await _client
                .from(DatabaseTables.listenerConversation)
                .select(
                  'id, patient_id, listener_id, status, started_at, ended_at, '
                  'request_status, accepted_at, patient_rating, patient_remark, '
                  'rated_at',
                )
                .eq('listener_id', listenerId)
                .order('started_at', ascending: false))
            .cast<Map<String, dynamic>>();

    if (sessionRows.isEmpty) {
      return const [];
    }

    final patientIds = <String>{
      for (final row in sessionRows)
        if (row['patient_id'] != null) row['patient_id'].toString(),
    };
    final patientsById = await _fetchPatients(patientIds);

    return [
      for (final row in sessionRows)
        ListenerSession.fromRow(
          row,
          patientName:
              patientsById[row['patient_id']?.toString()]?['name'] as String?,
        ),
    ];
  }

  Future<List<ListenerApplication>> fetchApplications() async {
    final applicationRows =
        (await _client
                .from(DatabaseTables.listenerApplications)
                .select()
                .order('submitted_at', ascending: false))
            .cast<Map<String, dynamic>>();

    if (applicationRows.isEmpty) {
      return const [];
    }

    final userIds = <String>{
      for (final row in applicationRows)
        if (row['user_id'] != null) row['user_id'].toString(),
    };
    final patientsById = await _fetchPatients(userIds);

    return [
      for (final row in applicationRows)
        ListenerApplication.fromRow(
          row,
          phoneNo:
              patientsById[row['user_id']?.toString()]?['phoneno'] as String?,
          avatarUrl:
              patientsById[row['user_id']?.toString()]?['avatar_url']
                  as String?,
        ),
    ];
  }

  Future<void> approveApplication(String applicationId) {
    return _client.rpc(
      'approve_listener_application',
      params: {'application_id': applicationId},
    );
  }

  Future<void> rejectApplication({
    required String applicationId,
    required String reason,
  }) {
    return _client.rpc(
      'reject_listener_application',
      params: {'application_id': applicationId, 'reason': reason},
    );
  }

  Future<void> deactivateListener({
    required String listenerId,
    required String reason,
  }) {
    return _client.rpc(
      'deactivate_listener',
      params: {'listener_id': listenerId, 'reason': reason},
    );
  }

  Future<void> reactivateListener(String listenerId) {
    return _client.rpc(
      'reactivate_listener',
      params: {'listener_id': listenerId},
    );
  }

  Future<Map<String, Map<String, dynamic>>> _fetchPatients(
    Set<String> userIds,
  ) async {
    if (userIds.isEmpty) {
      return {};
    }

    final rows =
        (await _client
                .from(DatabaseTables.patients)
                .select('id, name, gender, phoneno, avatar_url')
                .inFilter('id', userIds.toList()))
            .cast<Map<String, dynamic>>();

    return {
      for (final row in rows)
        if (row['id'] != null) row['id'].toString(): row,
    };
  }
}
