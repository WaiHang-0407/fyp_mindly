import '../repositories/dashboard_repository.dart';

class DashboardMetrics {
  const DashboardMetrics({
    required this.totalUsers,
    required this.pendingReports,
    required this.activities,
    required this.activeListeners,
  });

  final int totalUsers;
  final int pendingReports;
  final int activities;
  final int activeListeners;
}

class ModerationQueueSummary {
  const ModerationQueueSummary({
    required this.pendingListenerApplications,
    required this.pendingPostReports,
    required this.pendingCommentReports,
    required this.pendingUserReports,
    required this.hiddenContentCount,
  });

  final int pendingListenerApplications;
  final int pendingPostReports;
  final int pendingCommentReports;
  final int pendingUserReports;

  /// Archived posts + comments — hidden from the community but recoverable,
  /// so worth an admin passing an eye over.
  final int hiddenContentCount;
}

class DashboardService {
  DashboardService({DashboardRepository? dashboardRepository})
    : _dashboardRepository = dashboardRepository ?? DashboardRepository();

  final DashboardRepository _dashboardRepository;

  Future<DashboardMetrics> fetchMetrics() async {
    final usersFuture = _dashboardRepository.countUsers();
    final reportsFuture = _dashboardRepository.countPendingReports();
    final activitiesFuture = _dashboardRepository.countActivities();
    final activeListenersFuture = _dashboardRepository.countActiveListeners();

    return DashboardMetrics(
      totalUsers: await usersFuture,
      pendingReports: await reportsFuture,
      activities: await activitiesFuture,
      activeListeners: await activeListenersFuture,
    );
  }

  Future<ModerationQueueSummary> fetchQueueSummary() async {
    final applicationsFuture = _dashboardRepository
        .countPendingListenerApplications();
    final postReportsFuture = _dashboardRepository.countPendingPostReports();
    final commentReportsFuture = _dashboardRepository
        .countPendingCommentReports();
    final userReportsFuture = _dashboardRepository.countPendingUserReports();
    final archivedPostsFuture = _dashboardRepository.countArchivedPosts();
    final archivedCommentsFuture = _dashboardRepository
        .countArchivedComments();

    final hiddenContentCount =
        await archivedPostsFuture + await archivedCommentsFuture;

    return ModerationQueueSummary(
      pendingListenerApplications: await applicationsFuture,
      pendingPostReports: await postReportsFuture,
      pendingCommentReports: await commentReportsFuture,
      pendingUserReports: await userReportsFuture,
      hiddenContentCount: hiddenContentCount,
    );
  }
}
