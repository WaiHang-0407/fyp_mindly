import '../repositories/dashboard_repository.dart';

class DashboardMetrics {
  const DashboardMetrics({
    required this.totalUsers,
    required this.pendingReports,
    required this.activities,
    required this.chatSessions,
  });

  final int totalUsers;
  final int pendingReports;
  final int activities;
  final int chatSessions;
}

class DashboardService {
  DashboardService({DashboardRepository? dashboardRepository})
    : _dashboardRepository = dashboardRepository ?? DashboardRepository();

  final DashboardRepository _dashboardRepository;

  Future<DashboardMetrics> fetchMetrics() async {
    final usersFuture = _dashboardRepository.countUsers();
    final reportsFuture = _dashboardRepository.countPendingReports();
    final activitiesFuture = _dashboardRepository.countActivities();
    final chatSessionsFuture = _dashboardRepository.countChatSessions();

    return DashboardMetrics(
      totalUsers: await usersFuture,
      pendingReports: await reportsFuture,
      activities: await activitiesFuture,
      chatSessions: await chatSessionsFuture,
    );
  }
}
