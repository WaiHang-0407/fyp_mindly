import 'package:flutter/material.dart';

import '../../controllers/dashboard_controller.dart';
import '../../models/admin_profile.dart';
import '../../services/dashboard_service.dart';
import 'admin_activity_logs.dart';
import 'activities.dart';
import 'activity_paths.dart';
import 'affirmations.dart';
import 'community.dart';
import 'daily_activities.dart';
import 'feedback.dart';
import 'listeners.dart';
import 'notifications.dart';
import 'reports.dart';
import 'sponsorships.dart';
import 'users.dart';

enum AdminSection {
  home,
  users,
  listeners,
  reports,
  activityPaths,
  community,
  activities,
  sponsorships,
  affirmations,
  dailyActivities,
  notifications,
  activityLogs,
  feedback,
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.adminProfile, this.onSignOut});

  final AdminProfile? adminProfile;
  final VoidCallback? onSignOut;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  AdminSection _selectedSection = AdminSection.home;
  bool _openListenerApplicationsOnNav = false;

  void _selectSection(AdminSection section) {
    setState(() {
      _selectedSection = section;
      _openListenerApplicationsOnNav = false;
    });
  }

  void _openListenerApplications() {
    setState(() {
      _selectedSection = AdminSection.listeners;
      _openListenerApplicationsOnNav = true;
    });
  }

  Widget _contentForSection() {
    return switch (_selectedSection) {
      AdminSection.home => _HomeContent(
        onOpenListenerApplications: _openListenerApplications,
        onSelectSection: _selectSection,
      ),
      AdminSection.users => UsersPage(),
      AdminSection.listeners => ListenersPage(
        initialTab: _openListenerApplicationsOnNav
            ? ListenersPageTab.applications
            : ListenersPageTab.listeners,
      ),
      AdminSection.reports => ReportsPage(),
      AdminSection.activityPaths => ActivityPathsPage(),
      AdminSection.community => CommunityPage(),
      AdminSection.activities => ActivitiesPage(),
      AdminSection.sponsorships => SponsorshipsPage(),
      AdminSection.affirmations => AffirmationsPage(),
      AdminSection.dailyActivities => DailyActivitiesPage(),
      AdminSection.notifications => NotificationsPage(),
      AdminSection.activityLogs => AdminActivityLogsPage(),
      AdminSection.feedback => FeedbackPage(),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          _Sidebar(
            adminProfile: widget.adminProfile,
            onSignOut: widget.onSignOut,
            selectedSection: _selectedSection,
            onSelectSection: _selectSection,
          ),
          Expanded(child: _contentForSection()),
        ],
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.adminProfile,
    required this.onSignOut,
    required this.selectedSection,
    required this.onSelectSection,
  });

  final AdminProfile? adminProfile;
  final VoidCallback? onSignOut;
  final AdminSection selectedSection;
  final ValueChanged<AdminSection> onSelectSection;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 260,
      color: Color(0xFF14211D),
      padding: EdgeInsets.fromLTRB(20, 24, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _BrandMark(),
              SizedBox(width: 12),
              Text(
                'Mindly',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          SizedBox(height: 32),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _NavItem(
                  icon: Icons.home_outlined,
                  label: 'Home',
                  selected: selectedSection == AdminSection.home,
                  onTap: () => onSelectSection(AdminSection.home),
                ),
                _NavItem(
                  icon: Icons.people_alt_outlined,
                  label: 'Users',
                  selected: selectedSection == AdminSection.users,
                  onTap: () => onSelectSection(AdminSection.users),
                ),
                _NavItem(
                  icon: Icons.headset_mic_outlined,
                  label: 'Listeners',
                  selected: selectedSection == AdminSection.listeners,
                  onTap: () => onSelectSection(AdminSection.listeners),
                ),
                _NavItem(
                  icon: Icons.report_outlined,
                  label: 'Reports',
                  selected: selectedSection == AdminSection.reports,
                  onTap: () => onSelectSection(AdminSection.reports),
                ),
                _NavItem(
                  icon: Icons.route_outlined,
                  label: 'Activity Path',
                  selected: selectedSection == AdminSection.activityPaths,
                  onTap: () => onSelectSection(AdminSection.activityPaths),
                ),
                _NavItem(
                  icon: Icons.forum_outlined,
                  label: 'Community',
                  selected: selectedSection == AdminSection.community,
                  onTap: () => onSelectSection(AdminSection.community),
                ),
                _NavItem(
                  icon: Icons.event_outlined,
                  label: 'Community Activities',
                  selected: selectedSection == AdminSection.activities,
                  onTap: () => onSelectSection(AdminSection.activities),
                ),
                _NavItem(
                  icon: Icons.volunteer_activism_outlined,
                  label: 'Sponsorships',
                  selected: selectedSection == AdminSection.sponsorships,
                  onTap: () => onSelectSection(AdminSection.sponsorships),
                ),
                _NavItem(
                  icon: Icons.format_quote,
                  label: 'Affirmations',
                  selected: selectedSection == AdminSection.affirmations,
                  onTap: () => onSelectSection(AdminSection.affirmations),
                ),
                _NavItem(
                  icon: Icons.self_improvement_outlined,
                  label: 'Daily Activities',
                  selected: selectedSection == AdminSection.dailyActivities,
                  onTap: () => onSelectSection(AdminSection.dailyActivities),
                ),
                _NavItem(
                  icon: Icons.campaign_outlined,
                  label: 'Notifications',
                  selected: selectedSection == AdminSection.notifications,
                  onTap: () => onSelectSection(AdminSection.notifications),
                ),
                _NavItem(
                  icon: Icons.analytics_outlined,
                  label: 'Activity Logs',
                  selected: selectedSection == AdminSection.activityLogs,
                  onTap: () => onSelectSection(AdminSection.activityLogs),
                ),
                _NavItem(
                  icon: Icons.feedback_outlined,
                  label: 'Feedback',
                  selected: selectedSection == AdminSection.feedback,
                  onTap: () => onSelectSection(AdminSection.feedback),
                ),
              ],
            ),
          ),
          SizedBox(height: 14),
          _AdminProfile(adminProfile: adminProfile, onSignOut: onSignOut),
        ],
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color(0xFFBFE8D8),
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
      child: SizedBox(
        width: 38,
        height: 38,
        child: Icon(
          Icons.psychology_alt_outlined,
          color: Color(0xFF14211D),
          size: 24,
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? Color(0xFF24463D) : Colors.transparent,
        borderRadius: BorderRadius.all(Radius.circular(8)),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.all(Radius.circular(8)),
          child: SizedBox(
            height: 46,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Icon(
                    icon,
                    color: selected ? Colors.white : Color(0xFF9FB3AD),
                    size: 21,
                  ),
                  SizedBox(width: 12),
                  Text(
                    label,
                    style: TextStyle(
                      color: selected ? Colors.white : Color(0xFF9FB3AD),
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminProfile extends StatelessWidget {
  const _AdminProfile({required this.adminProfile, required this.onSignOut});

  final AdminProfile? adminProfile;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) {
    final email = adminProfile?.email;

    return Row(
      children: [
        const CircleAvatar(
          radius: 18,
          backgroundColor: Color(0xFFBFE8D8),
          child: Icon(
            Icons.admin_panel_settings_outlined,
            color: Color(0xFF14211D),
            size: 20,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Admin',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                email?.isNotEmpty == true ? email! : 'Web console',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFF9FB3AD), fontSize: 12),
              ),
            ],
          ),
        ),
        if (onSignOut != null)
          IconButton(
            onPressed: onSignOut,
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout, color: Color(0xFF9FB3AD), size: 20),
          ),
      ],
    );
  }
}

class _HomeContent extends StatefulWidget {
  const _HomeContent({
    required this.onOpenListenerApplications,
    required this.onSelectSection,
  });

  final VoidCallback onOpenListenerApplications;
  final ValueChanged<AdminSection> onSelectSection;

  @override
  State<_HomeContent> createState() => _HomeContentState();
}

class _HomeContentState extends State<_HomeContent> {
  final _dashboardController = DashboardController();

  @override
  void initState() {
    super.initState();
    _dashboardController.addListener(_handleChanged);
    _dashboardController.loadMetrics();
  }

  @override
  void dispose() {
    _dashboardController.removeListener(_handleChanged);
    _dashboardController.dispose();
    super.dispose();
  }

  void _handleChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Header(
              isLoading: _dashboardController.isLoading,
              onRefresh: _dashboardController.loadMetrics,
            ),
            SizedBox(height: 28),
            if (_dashboardController.errorMessage != null) ...[
              Text(
                _dashboardController.errorMessage!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 14),
            ],
            _MetricGrid(
              metrics: _dashboardController.metrics,
              isLoading: _dashboardController.isLoading,
            ),
            SizedBox(height: 22),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 3,
                    child: _ReviewQueue(
                      summary: _dashboardController.queueSummary,
                      isLoading: _dashboardController.isLoading,
                      onOpenListenerApplications:
                          widget.onOpenListenerApplications,
                      onOpenReports: () =>
                          widget.onSelectSection(AdminSection.reports),
                      onOpenCommunity: () =>
                          widget.onSelectSection(AdminSection.community),
                    ),
                  ),
                  SizedBox(width: 22),
                  Expanded(
                    flex: 2,
                    child: _SystemPanel(
                      onSelectSection: widget.onSelectSection,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.isLoading, required this.onRefresh});

  final bool isLoading;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Admin Home',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF17201D),
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Overview for moderation, community activity, and platform operations.',
                style: TextStyle(color: Color(0xFF66736F), fontSize: 15),
              ),
            ],
          ),
        ),
        IconButton.filledTonal(
          onPressed: null,
          tooltip: 'Notifications',
          icon: Icon(Icons.notifications_outlined),
        ),
        SizedBox(width: 10),
        IconButton.filled(
          onPressed: isLoading ? null : onRefresh,
          tooltip: 'Refresh',
          icon: Icon(Icons.refresh),
        ),
      ],
    );
  }
}

class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.metrics, required this.isLoading});

  final DashboardMetrics? metrics;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final displayMetrics = metrics;

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth < 900 ? 2 : 4;

        return GridView.count(
          crossAxisCount: columns,
          crossAxisSpacing: 14,
          mainAxisSpacing: 14,
          childAspectRatio: columns == 2 ? 2.2 : 1.65,
          shrinkWrap: true,
          physics: NeverScrollableScrollPhysics(),
          children: [
            _MetricCard(
              icon: Icons.people_alt_outlined,
              label: 'Total users',
              value: displayMetrics == null
                  ? '-'
                  : '${displayMetrics.totalUsers}',
              isLoading: isLoading,
            ),
            _MetricCard(
              icon: Icons.flag_outlined,
              label: 'Pending reports',
              value: displayMetrics == null
                  ? '-'
                  : '${displayMetrics.pendingReports}',
              isLoading: isLoading,
            ),
            _MetricCard(
              icon: Icons.event_available_outlined,
              label: 'Activities',
              value: displayMetrics == null
                  ? '-'
                  : '${displayMetrics.activities}',
              isLoading: isLoading,
            ),
            _MetricCard(
              icon: Icons.headset_mic_outlined,
              label: 'Active listeners',
              value: displayMetrics == null
                  ? '-'
                  : '${displayMetrics.activeListeners}',
              isLoading: isLoading,
            ),
          ],
        );
      },
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    this.isLoading = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
      child: Padding(
        padding: EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Color(0xFF1F7A64), size: 25),
            Spacer(),
            if (isLoading && value == '-')
              SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            else
              Text(
                value,
                style: TextStyle(
                  color: Color(0xFF17201D),
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                ),
              ),
            SizedBox(height: 4),
            Text(label, style: TextStyle(color: Color(0xFF66736F))),
          ],
        ),
      ),
    );
  }
}

class _ReviewQueue extends StatelessWidget {
  const _ReviewQueue({
    required this.summary,
    required this.isLoading,
    required this.onOpenListenerApplications,
    required this.onOpenReports,
    required this.onOpenCommunity,
  });

  final ModerationQueueSummary? summary;
  final bool isLoading;
  final VoidCallback onOpenListenerApplications;
  final VoidCallback onOpenReports;
  final VoidCallback onOpenCommunity;

  String _countLabel(int? count, String noun) {
    if (count == null) return 'Loading...';
    if (count == 0) return 'Nothing pending';
    return '$count $noun';
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Moderation Queue',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Color(0xFF17201D),
              ),
            ),
            SizedBox(height: 14),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _QueueRow(
                    icon: Icons.headset_mic_outlined,
                    title: 'Listener applications',
                    status: _countLabel(
                      summary?.pendingListenerApplications,
                      'awaiting review',
                    ),
                    onTap: onOpenListenerApplications,
                  ),
                  _QueueRow(
                    icon: Icons.article_outlined,
                    title: 'Reported posts',
                    status: _countLabel(summary?.pendingPostReports, 'pending'),
                    onTap: onOpenReports,
                  ),
                  _QueueRow(
                    icon: Icons.comment_outlined,
                    title: 'Reported comments',
                    status: _countLabel(
                      summary?.pendingCommentReports,
                      'pending',
                    ),
                    onTap: onOpenReports,
                  ),
                  _QueueRow(
                    icon: Icons.person_off_outlined,
                    title: 'Reported users',
                    status: _countLabel(summary?.pendingUserReports, 'pending'),
                    onTap: onOpenReports,
                  ),
                  _QueueRow(
                    icon: Icons.visibility_off_outlined,
                    title: 'Hidden content',
                    status: _countLabel(
                      summary?.hiddenContentCount,
                      'archived',
                    ),
                    onTap: onOpenCommunity,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QueueRow extends StatelessWidget {
  const _QueueRow({
    required this.icon,
    required this.title,
    required this.status,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String status;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Container(
      height: 58,
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: Color(0xFFE8ECEA))),
      ),
      child: Row(
        children: [
          Icon(icon, color: Color(0xFF1F7A64), size: 22),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          SizedBox(width: 8),
          Text(
            status,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: Color(0xFF66736F), fontSize: 13),
          ),
          if (onTap != null) ...[
            SizedBox(width: 8),
            Icon(Icons.chevron_right, color: Color(0xFF66736F), size: 18),
          ],
        ],
      ),
    );

    if (onTap == null) {
      return row;
    }

    return InkWell(onTap: onTap, child: row);
  }
}

class _SystemPanel extends StatelessWidget {
  const _SystemPanel({required this.onSelectSection});

  final ValueChanged<AdminSection> onSelectSection;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'System Areas',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Color(0xFF17201D),
              ),
            ),
            SizedBox(height: 14),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _AreaChip(
                    label: 'Users',
                    onTap: () => onSelectSection(AdminSection.users),
                  ),
                  _AreaChip(
                    label: 'Listeners',
                    onTap: () => onSelectSection(AdminSection.listeners),
                  ),
                  _AreaChip(
                    label: 'Posts and comments',
                    onTap: () => onSelectSection(AdminSection.community),
                  ),
                  _AreaChip(
                    label: 'Reports',
                    onTap: () => onSelectSection(AdminSection.reports),
                  ),
                  _AreaChip(
                    label: 'Activities',
                    onTap: () => onSelectSection(AdminSection.activities),
                  ),
                  _AreaChip(
                    label: 'Sponsorships',
                    onTap: () => onSelectSection(AdminSection.sponsorships),
                  ),
                  _AreaChip(
                    label: 'Logs',
                    onTap: () => onSelectSection(AdminSection.activityLogs),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AreaChip extends StatelessWidget {
  const _AreaChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 10),
      child: Material(
        color: Color(0xFFF0F4F2),
        borderRadius: BorderRadius.all(Radius.circular(8)),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.all(Radius.circular(8)),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF243B34),
                    ),
                  ),
                ),
                Icon(Icons.chevron_right, size: 18, color: Color(0xFF66736F)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
