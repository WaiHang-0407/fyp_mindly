// repositories/activity_repository.dart
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/community_activity.dart';
import 'activities_table_repository.dart';
import 'activity_registrations_table_repository.dart';
import 'daily_mood_repository.dart';
import 'reports_table_repository.dart';
import 'user_activity_logs_table_repository.dart';

class CommunityActivityRepository {
  final supabase = Supabase.instance.client;
  final _activitiesTable = ActivitiesTableRepository();
  final _activityRegistrationsTable = ActivityRegistrationsTableRepository();
  final _activityLogsTable = UserActivityLogsTableRepository();
  final _reportsTable = ReportsTableRepository();
  final _dailyMoodRepository = DailyMoodRepository();

  String get _uid => supabase.auth.currentUser!.id;

  Future<List<CommunityActivity>> getActivities() async {
    final data = await _activitiesTable.getVisibleActivities();

    final activityIds = data.map((a) => a['id']).toList();
    List<dynamic> registrations = [];
    List<dynamic> allRegistrations = [];

    try {
      registrations = await _activityRegistrationsTable.findActiveRegistrations(
        _uid,
        activityIds,
      );
    } catch (_) {
      registrations = [];
    }

    try {
      allRegistrations = await _activityRegistrationsTable
          .findActiveRegistrationsForActivities(activityIds);
    } catch (_) {
      allRegistrations = [];
    }

    final registeredIds = registrations.map((r) => r['activity_id']).toSet();
    final ownRegistrationByActivityId = <String, dynamic>{
      for (final row in registrations) row['activity_id']: row,
    };
    final registrationCounts = <String, int>{};
    for (final row in allRegistrations) {
      final activityId = row['activity_id'] as String?;
      if (activityId == null) continue;
      registrationCounts[activityId] =
          (registrationCounts[activityId] ?? 0) + 1;
    }

    return data.map((a) {
      final map = <String, dynamic>{
        ...Map<String, dynamic>.from(a),
        'registered_count': registrationCounts[a['id']] ?? 0,
      };
      final ownRegistration = ownRegistrationByActivityId[a['id']];
      return CommunityActivity.fromMap(
        map,
        isRegistered: registeredIds.contains(a['id']),
        userRating: ownRegistration?['rating'] as int?,
        userRemark: ownRegistration?['remark'] as String?,
      );
    }).toList();
  }

  /// One upcoming activity that's still open to register for (not full,
  /// registration deadline not passed, not already joined by this user),
  /// tagged for how the patient has been feeling lately — for a single
  /// home-page suggestion. Returns null when nothing matches; this slot is
  /// not meant to always be filled.
  Future<CommunityActivity?> getSuggestedOpenActivity() async {
    final activities = await getActivities();
    final now = DateTime.now();

    final open = <CommunityActivity>[];
    for (final activity in activities) {
      if (activity.isRegistered) continue;
      if (activity.eventDate == null || !activity.eventDate!.isAfter(now)) {
        continue;
      }
      if (activity.registrationDeadline != null &&
          !activity.registrationDeadline!.isAfter(now)) {
        continue;
      }
      final isFull =
          activity.maxParticipants != null &&
          activity.registeredCount >= activity.maxParticipants!;
      if (isFull) continue;

      open.add(activity);
    }

    if (open.isEmpty) return null;

    final recentMood = await _dailyMoodRepository.getMostRecentMood(
      patientId: _uid,
    );
    if (recentMood == null) return null;

    for (final activity in open) {
      if (activity.moodTags.contains(recentMood.mood)) {
        return activity;
      }
    }

    return null;
  }

  Future<CommunityActivity?> getActivityById(String activityId) async {
    final row = await _activitiesTable.getVisibleActivityById(activityId);
    if (row == null) return null;

    bool isRegistered = false;
    int? userRating;
    String? userRemark;
    var registeredCount = 0;

    try {
      final registrations = await _activityRegistrationsTable
          .findActiveRegistrations(_uid, [activityId]);
      final ownRegistration = registrations.firstWhere(
        (r) => r['activity_id'] == activityId,
        orElse: () => null,
      );
      isRegistered = ownRegistration != null;
      userRating = ownRegistration?['rating'] as int?;
      userRemark = ownRegistration?['remark'] as String?;
    } catch (_) {
      isRegistered = false;
    }

    try {
      final allRegistrations = await _activityRegistrationsTable
          .findActiveRegistrationsForActivities([activityId]);
      registeredCount = allRegistrations
          .where((r) => r['activity_id'] == activityId)
          .length;
    } catch (_) {
      registeredCount = 0;
    }

    return CommunityActivity.fromMap(
      {...row, 'registered_count': registeredCount},
      isRegistered: isRegistered,
      userRating: userRating,
      userRemark: userRemark,
    );
  }

  Future<void> rateActivity(
    String activityId, {
    required int rating,
    String? remark,
  }) async {
    await _activityRegistrationsTable.rate(
      activityId: activityId,
      patientId: _uid,
      rating: rating,
      remark: remark,
    );
    await _log('activity_rated', targetId: activityId);
  }

  Future<void> register(String activityId) async {
    await _activityRegistrationsTable.register(activityId, _uid);
    await _log('activity_registered', targetId: activityId);
  }

  Future<void> cancelRegistration(String activityId) async {
    await _activityRegistrationsTable.cancel(activityId, _uid);
    await _log('activity_cancelled', targetId: activityId);
  }

  Future<void> reportActivity(String activityId, String reason) async {
    await _reportsTable.insertActivityReport(
      reporterId: _uid,
      activityId: activityId,
      reason: reason,
    );
    await _log('activity_reported', targetId: activityId);
  }

  Future<void> _log(String action, {String? targetId}) async {
    await _activityLogsTable.insert(
      patientId: _uid,
      action: action,
      targetType: 'activity',
      targetId: targetId,
    );
  }
}
