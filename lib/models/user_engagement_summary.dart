import 'patient_activity_log_entry.dart';

class UserEngagementSummary {
  const UserEngagementSummary({
    required this.postsCount,
    required this.commentsCount,
    required this.activitiesJoinedCount,
    required this.dailyActivitiesCompletedCount,
    required this.recentActionsCount,
    required this.lastActiveAt,
    required this.recentLogs,
  });

  final int postsCount;
  final int commentsCount;
  final int activitiesJoinedCount;
  final int dailyActivitiesCompletedCount;

  /// Count of entries in `user_activity_logs` over the trailing window
  /// (see UserInsightsService.engagementWindow) — the basis for
  /// [engagementLevel].
  final int recentActionsCount;
  final DateTime? lastActiveAt;
  final List<PatientActivityLogEntry> recentLogs;

  String get engagementLevel {
    if (recentActionsCount <= 0) return 'Inactive';
    if (recentActionsCount < 5) return 'Low';
    if (recentActionsCount < 15) return 'Moderate';
    return 'High';
  }
}
