import '../models/user_engagement_summary.dart';
import '../models/user_mood_summary.dart';
import '../repositories/user_insights_repository.dart';

class UserInsightsService {
  UserInsightsService({UserInsightsRepository? userInsightsRepository})
    : _userInsightsRepository =
          userInsightsRepository ?? UserInsightsRepository();

  final UserInsightsRepository _userInsightsRepository;

  static const moodWindowDays = 30;
  static const engagementWindowDays = 30;

  Future<UserMoodSummary> fetchMoodSummary(String patientId) async {
    final end = DateTime.now();
    final start = end.subtract(const Duration(days: moodWindowDays));

    final entries = await _userInsightsRepository.fetchMoods(
      patientId: patientId,
      start: start,
      end: end,
    );

    return UserMoodSummary.fromEntries(entries);
  }

  Future<UserEngagementSummary> fetchEngagementSummary(String patientId) async {
    final since = DateTime.now().subtract(
      const Duration(days: engagementWindowDays),
    );

    final postsCountFuture = _userInsightsRepository.countPosts(patientId);
    final commentsCountFuture = _userInsightsRepository.countComments(
      patientId,
    );
    final activitiesJoinedFuture = _userInsightsRepository
        .countActivitiesJoined(patientId);
    final dailyActivitiesFuture = _userInsightsRepository
        .countDailyActivitiesCompleted(patientId);
    final recentActionsCountFuture = _userInsightsRepository
        .countActivityLogsSince(patientId: patientId, since: since);
    final recentLogsFuture = _userInsightsRepository.fetchRecentActivityLogs(
      patientId: patientId,
    );

    final postsCount = await postsCountFuture;
    final commentsCount = await commentsCountFuture;
    final activitiesJoinedCount = await activitiesJoinedFuture;
    final dailyActivitiesCompletedCount = await dailyActivitiesFuture;
    final recentActionsCount = await recentActionsCountFuture;
    final recentLogs = await recentLogsFuture;

    return UserEngagementSummary(
      postsCount: postsCount,
      commentsCount: commentsCount,
      activitiesJoinedCount: activitiesJoinedCount,
      dailyActivitiesCompletedCount: dailyActivitiesCompletedCount,
      recentActionsCount: recentActionsCount,
      lastActiveAt: recentLogs.isEmpty ? null : recentLogs.first.createdAt,
      recentLogs: recentLogs,
    );
  }
}
