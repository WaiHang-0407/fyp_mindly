import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../controllers/community_activity_controller.dart';
import '../../controllers/weekly_report_controller.dart';
import '../../models/community_activity.dart';
import '../../models/daily_mood.dart';
import '../../models/user_daily_activity.dart';
import '../../repositories/community_activity_table_repository.dart';
import '../../repositories/daily_activity_repository.dart';
import '../../repositories/daily_mood_repository.dart';
import '../../repositories/user_role_repository.dart';
import '../../services/affirmation_selection_service.dart';
import '../../services/subscription_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/bottom_nav_bar.dart';
import '../../widgets/gradient_background.dart';
import '../../widgets/notification_bell_button.dart';
import '../../widgets/profile_menu_button.dart';
import 'apply_listener.dart';
import 'community_activity_detail.dart';
import 'daily_activity_timer.dart';
import 'subscription_plans.dart';
import 'weekly_report.dart';

class HomePatientPage extends StatefulWidget {
  const HomePatientPage({super.key});

  @override
  State<HomePatientPage> createState() => _HomePatientPageState();
}

class _HomePatientPageState extends State<HomePatientPage> {
  final DailyMoodRepository _dailyMoodRepository = DailyMoodRepository();
  final DailyActivityRepository _dailyActivityRepository =
      DailyActivityRepository();
  final SubscriptionService _subscriptionService = SubscriptionService();
  final UserRoleRepository _userRoleRepository = UserRoleRepository();
  final CommunityActivityRepository _communityActivityRepository =
      CommunityActivityRepository();
  late final Future<SelectedAffirmation?> _affirmationFuture;
  String? _selectedDailyMood;
  bool _isDailyMoodSaving = false;
  List<UserDailyActivity> _dailyActivities = [];
  bool _isDailyActivitiesLoading = true;
  bool _isCheckingSubscription = true;
  bool _hasActiveSubscription = false;
  bool _isCheckingListenerMode = true;
  bool _canAccessListenerMode = false;
  CommunityActivity? _suggestedActivity;
  bool _isLoadingSuggestedActivity = true;

  static const List<_DailyMoodOption> _dailyMoodOptions = [
    _DailyMoodOption('Low', Icons.cloud_outlined, Color(0xFFFF8A8A)),
    _DailyMoodOption('Fine', Icons.wb_cloudy_outlined, Color(0xFFFFC56D)),
    _DailyMoodOption('Calm', Icons.spa_outlined, Color(0xFF8FE3D1)),
    _DailyMoodOption('Happy', Icons.sentiment_satisfied_alt, Color(0xFFFFD166)),
    _DailyMoodOption('Energetic', Icons.bolt_rounded, Color(0xFF9EF6B0)),
  ];

  @override
  void initState() {
    super.initState();
    _affirmationFuture = AffirmationSelectionService().chooseForCurrentLogin();
    _loadDailyMood();
    _loadDailyActivities();
    _loadSubscriptionStatus();
    _loadListenerModeAccess();
    _loadSuggestedActivity();
  }

  Future<void> _loadSuggestedActivity() async {
    try {
      final activity =
          await _communityActivityRepository.getSuggestedOpenActivity();
      if (!mounted) return;
      setState(() {
        _suggestedActivity = activity;
        _isLoadingSuggestedActivity = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingSuggestedActivity = false);
    }
  }

  void _openSuggestedActivity() {
    final activity = _suggestedActivity;
    if (activity == null) return;

    final controller = CommunityActivityController();
    controller.activities = [activity];

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CommunityActivityDetailPage(
          activity: activity,
          controller: controller,
        ),
      ),
    );
  }

  Future<void> _loadSubscriptionStatus() async {
    final hasActiveSubscription = await _subscriptionService
        .hasActiveSubscription();
    if (!mounted) return;
    setState(() {
      _hasActiveSubscription = hasActiveSubscription;
      _isCheckingSubscription = false;
    });
  }

  Future<void> _loadListenerModeAccess() async {
    final canAccess = await _userRoleRepository.canAccessListenerMode();
    if (!mounted) return;
    setState(() {
      _canAccessListenerMode = canAccess;
      _isCheckingListenerMode = false;
    });
  }

  void _openSubscriptionPlans() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SubscriptionPlansPage()),
    );
  }

  void _openApplyListener() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ApplyListenerPage()),
    );
  }

  void _openWeeklyReport() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const WeeklyReportPage()),
    );
  }

  Future<void> _loadDailyActivities() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) {
      setState(() => _isDailyActivitiesLoading = false);
      return;
    }

    final activities = await _dailyActivityRepository.getTodaysActivities(
      patientId: userId,
      date: DateTime.now(),
    );

    if (!mounted) return;
    setState(() {
      _dailyActivities = activities;
      _isDailyActivitiesLoading = false;
    });
  }

  Future<void> _toggleDailyActivity(UserDailyActivity item) async {
    final index = _dailyActivities.indexWhere((a) => a.id == item.id);
    if (index == -1) return;

    final updated = item.copyWith(isCompleted: !item.isCompleted);
    setState(() => _dailyActivities[index] = updated);

    try {
      await _dailyActivityRepository.setCompleted(
        id: updated.id,
        isCompleted: updated.isCompleted,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _dailyActivities[index] = item);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to update that activity right now.')),
      );
    }
  }

  Future<void> _openActivityTimer(UserDailyActivity item) async {
    final completed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => DailyActivityTimerPage(item: item)),
    );

    if (completed != true) return;
    if (!mounted) return;
    await _toggleDailyActivity(item);
  }

  Future<void> _loadDailyMood() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;

    final dailyMood = await _dailyMoodRepository.getMoodForDate(
      patientId: userId,
      date: DateTime.now(),
    );

    if (!mounted) return;
    setState(() => _selectedDailyMood = dailyMood?.mood);
  }

  Future<void> _selectDailyMood(String mood) async {
    if (_isDailyMoodSaving) return;

    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in again before saving your mood.')),
      );
      return;
    }

    final previousMood = _selectedDailyMood;
    setState(() {
      _selectedDailyMood = mood;
      _isDailyMoodSaving = true;
    });

    try {
      await _dailyMoodRepository.upsertMood(
        DailyMood(patientId: userId, mood: mood, moodDate: DateTime.now()),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _selectedDailyMood = previousMood);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to save your mood right now.')),
      );
    } finally {
      if (mounted) setState(() => _isDailyMoodSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GradientBackground(
      child: MainTabSwipeWrapper(
        currentIndex: 0,
        child: Scaffold(
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
 title: Text(
              'Home',
              style: TextStyle(
                color: context.colors.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
            actions: const [
              NotificationBellButton(),
              ProfileMenuButton(),
            ],
          ),
          bottomNavigationBar: BottomNavBar(currentIndex: 0),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FutureBuilder<SelectedAffirmation?>(
                    future: _affirmationFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
 return _AffirmationPanel(
                          child: SizedBox(
                            height: 96,
                            child: Center(
                              child: CircularProgressIndicator(
                                color: context.colors.ink,
                              ),
                            ),
                          ),
                        );
                      }

                      final selected = snapshot.data;
                      if (selected == null) return const SizedBox.shrink();

                      return _AffirmationPanel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: context.colors.ink.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
 child: Icon(
                                    Icons.auto_awesome_rounded,
                                    color: context.colors.ink,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
 Text(
                                        "Today's affirmation",
                                        style: TextStyle(
                                          color: context.colors.ink,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _weatherLabel(selected),
 style: TextStyle(
                                          color: context.colors.ink.withValues(alpha: 0.70),
                                          fontSize: 12.5,
                                          height: 1.25,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Text(
                              '"${selected.affirmation.text}"',
 style: TextStyle(
                                color: context.colors.ink,
                                fontSize: 20,
                                height: 1.38,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 18),
                  _DailyMoodSelector(
                    options: _dailyMoodOptions,
                    selectedMood: _selectedDailyMood,
                    isSaving: _isDailyMoodSaving,
                    onMoodSelected: _selectDailyMood,
                  ),
                  const SizedBox(height: 18),
                  _DailyActivitiesSection(
                    activities: _dailyActivities,
                    isLoading: _isDailyActivitiesLoading,
                    onUndo: _toggleDailyActivity,
                    onStart: _openActivityTimer,
                  ),
                  const SizedBox(height: 18),
                  _WeeklyReportLinkCard(onTap: _openWeeklyReport),
                  if (!_isLoadingSuggestedActivity &&
                      _suggestedActivity != null) ...[
                    const SizedBox(height: 18),
                    _CommunitySuggestionSection(
                      activity: _suggestedActivity!,
                      onTap: _openSuggestedActivity,
                    ),
                  ],
                  if (!_isCheckingSubscription && !_hasActiveSubscription) ...[
                    const SizedBox(height: 18),
                    _SubscriptionPromoSection(onViewPlans: _openSubscriptionPlans),
                  ],
                  if (!_isCheckingListenerMode && !_canAccessListenerMode) ...[
                    const SizedBox(height: 18),
                    _ApplyListenerSection(onApply: _openApplyListener),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }


  String _weatherLabel(SelectedAffirmation selected) {
    final weather = selected.weather;
    if (weather == null) {
      return 'Selected for you today.';
    }

    final temperature = weather.temperature;
    if (temperature == null) {
      return 'Selected for your current ${weather.category.toLowerCase()} weather.';
    }

    return 'Selected for your current ${weather.category.toLowerCase()} weather, ${temperature.round()} C.';
  }
}

class _AffirmationPanel extends StatelessWidget {
  final Widget child;

  const _AffirmationPanel({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: AppCard.decoration(context, ),
      child: child,
    );
  }
}

class _DailyMoodOption {
  final String label;
  final IconData icon;
  final Color color;

  const _DailyMoodOption(this.label, this.icon, this.color);
}

class _DailyMoodSelector extends StatelessWidget {
  final List<_DailyMoodOption> options;
  final String? selectedMood;
  final bool isSaving;
  final ValueChanged<String> onMoodSelected;

  const _DailyMoodSelector({
    required this.options,
    required this.selectedMood,
    required this.isSaving,
    required this.onMoodSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: AppCard.decoration(context, ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
 Expanded(
                child: Text(
                  'How are you feeling today?',
                  style: TextStyle(
                    color: context.colors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (isSaving)
 SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: context.colors.ink.withValues(alpha: 0.70),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: options.map((option) {
              final selected = selectedMood == option.label;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: option == options.last ? 0 : 8,
                  ),
                  child: _DailyMoodBox(
                    option: option,
                    selected: selected,
                    enabled: !isSaving,
                    onTap: () => onMoodSelected(option.label),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _DailyMoodBox extends StatelessWidget {
  final _DailyMoodOption option;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  const _DailyMoodBox({
    required this.option,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? option.color.withValues(alpha: 0.26)
          : context.colors.ink.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(AppCard.smallRadius),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(AppCard.smallRadius),
        child: Opacity(
          opacity: enabled ? 1 : 0.64,
          child: Container(
            height: 72,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppCard.smallRadius),
              border: Border.all(
                color: selected
                    ? option.color
                    : context.colors.ink.withValues(alpha: 0.14),
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  option.icon,
                  color: selected ? option.color : context.colors.ink.withValues(alpha: 0.70),
                  size: 21,
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    option.label,
                    maxLines: 1,
                    style: TextStyle(
                      color: selected ? context.colors.ink : context.colors.ink.withValues(alpha: 0.70),
                      fontSize: 11.5,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WeeklyReportLinkCard extends StatefulWidget {
  final VoidCallback onTap;

  const _WeeklyReportLinkCard({required this.onTap});

  @override
  State<_WeeklyReportLinkCard> createState() => _WeeklyReportLinkCardState();
}

class _WeeklyReportLinkCardState extends State<_WeeklyReportLinkCard> {
  final WeeklyReportController _controller = WeeklyReportController();
  late final Future<WeeklyReportData> _future = _controller.getWeeklyReportData();

  String _emoji(int score) {
    if (score >= 70) return '😊';
    if (score >= 40) return '😐';
    return '☹️';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: AppCard.decoration(context),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppCard.radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppCard.radius),
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Weekly Report',
                      style: TextStyle(
                        color: context.colors.ink,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Row(
                      children: [
                        Text(
                          'See all',
                          style: TextStyle(
                            color: context.colors.ink.withValues(alpha: 0.72),
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Icon(
                          Icons.chevron_right,
                          size: 18,
                          color: context.colors.ink.withValues(alpha: 0.54),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                FutureBuilder<WeeklyReportData>(
                  future: _future,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return SizedBox(
                        height: 44,
                        child: Center(
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: context.colors.ink.withValues(alpha: 0.4),
                            ),
                          ),
                        ),
                      );
                    }

                    final data = snapshot.data?.thisWeekData ?? const <DailyMoodData>[];
                    final withData = data.where((d) => d.hasData).toList();

                    if (withData.isEmpty) {
                      return Text(
                        'No mood data logged this week yet — check in or write a journal entry to see your trend.',
                        style: TextStyle(
                          color: context.colors.ink.withValues(alpha: 0.60),
                          fontSize: 12.5,
                          height: 1.4,
                        ),
                      );
                    }

                    final average =
                        withData.map((d) => d.score).reduce((a, b) => a + b) ~/
                        withData.length;

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(_emoji(average), style: const TextStyle(fontSize: 26)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Average mood: $average%',
                                style: TextStyle(
                                  color: context.colors.ink,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${withData.length}/${data.length} days logged this week',
                                style: TextStyle(
                                  color: context.colors.ink.withValues(alpha: 0.60),
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 100,
                          height: 40,
                          child: _MiniMoodSparkline(data: data),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniMoodSparkline extends StatelessWidget {
  final List<DailyMoodData> data;

  const _MiniMoodSparkline({required this.data});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _MiniMoodSparklinePainter(data: data, colors: context.colors),
      size: Size.infinite,
    );
  }
}

class _MiniMoodSparklinePainter extends CustomPainter {
  final List<DailyMoodData> data;
  final AppColors colors;

  _MiniMoodSparklinePainter({required this.data, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    if (data.length < 2) return;

    const verticalInset = 5.0;
    final points = <Offset>[];

    for (int i = 0; i < data.length; i++) {
      final x = (size.width / (data.length - 1)) * i;
      final y = (size.height - verticalInset * 2) -
              ((data[i].score / 100) * (size.height - verticalInset * 2)) +
          verticalInset;
      points.add(Offset(x, y));
    }

    for (int i = 0; i < points.length - 1; i++) {
      final bothHaveData = data[i].hasData && data[i + 1].hasData;
      final avgScore = ((data[i].score + data[i + 1].score) / 2).round();

      final paint = Paint()
        ..color = bothHaveData
            ? (avgScore >= 50 ? colors.success : colors.danger)
            : colors.ink.withValues(alpha: 0.2)
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;

      canvas.drawLine(points[i], points[i + 1], paint);
    }

    for (int i = 0; i < points.length; i++) {
      final paint = Paint()
        ..color = !data[i].hasData
            ? colors.ink.withValues(alpha: 0.3)
            : (data[i].score >= 50 ? colors.success : colors.danger)
        ..style = PaintingStyle.fill;

      canvas.drawCircle(points[i], data[i].hasData ? 3 : 2, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _MiniMoodSparklinePainter oldDelegate) {
    return oldDelegate.data != data;
  }
}

class _CommunitySuggestionSection extends StatelessWidget {
  final CommunityActivity activity;
  final VoidCallback onTap;

  const _CommunitySuggestionSection({required this.activity, required this.onTap});

  String _formatDate(DateTime dt) =>
      '${dt.day}/${dt.month}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final spotsLeft = activity.maxParticipants == null
        ? null
        : activity.maxParticipants! - activity.registeredCount;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: AppCard.decoration(context),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppCard.radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppCard.radius),
          onTap: onTap,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: context.colors.accentSecondary.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.event_available_outlined,
                  color: context.colors.accentSecondary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Still open for registration',
                      style: TextStyle(
                        color: context.colors.ink.withValues(alpha: 0.60),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      activity.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.colors.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        if (activity.eventDate != null)
                          _formatDate(activity.eventDate!),
                        if (spotsLeft != null) '$spotsLeft spots left',
                      ].join(' · '),
                      style: TextStyle(
                        color: context.colors.ink.withValues(alpha: 0.68),
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: context.colors.ink.withValues(alpha: 0.54),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SubscriptionPromoSection extends StatelessWidget {
  final VoidCallback onViewPlans;

  const _SubscriptionPromoSection({required this.onViewPlans});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: AppCard.decoration(context, ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: context.colors.accent.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
 child: Icon(
              Icons.workspace_premium_outlined,
              color: context.colors.accent,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
 Text(
                  'Unlock Mindly Premium',
                  style: TextStyle(
                    color: context.colors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Get 1-on-1 listener support and guided activity paths.',
                  style: TextStyle(
                    color: context.colors.ink.withValues(alpha: 0.68),
                    fontSize: 12.5,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: onViewPlans,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.colors.ink,
                      side: BorderSide(
                        color: context.colors.ink.withValues(alpha: 0.35),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'View Plans',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ApplyListenerSection extends StatelessWidget {
  final VoidCallback onApply;

  const _ApplyListenerSection({required this.onApply});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: AppCard.decoration(context, ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFB9A6FF).withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.volunteer_activism_outlined,
              color: Color(0xFFB9A6FF),
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
 Text(
                  'Become a Listener',
                  style: TextStyle(
                    color: context.colors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Support others on their mental health journey.',
                  style: TextStyle(
                    color: context.colors.ink.withValues(alpha: 0.68),
                    fontSize: 12.5,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: onApply,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.colors.ink,
                      side: BorderSide(
                        color: context.colors.ink.withValues(alpha: 0.35),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Apply Now',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyActivitiesSection extends StatelessWidget {
  final List<UserDailyActivity> activities;
  final bool isLoading;
  final ValueChanged<UserDailyActivity> onUndo;
  final ValueChanged<UserDailyActivity> onStart;

  const _DailyActivitiesSection({
    required this.activities,
    required this.isLoading,
    required this.onUndo,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: AppCard.decoration(context, ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
 Expanded(
                child: Text(
                  "Today's activities",
                  style: TextStyle(
                    color: context.colors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (isLoading)
 SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: context.colors.ink.withValues(alpha: 0.70),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
 Text(
            'Suggested for you — tap one to start its timer.',
            style: TextStyle(
              color: context.colors.ink.withValues(alpha: 0.70),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 16),
          if (!isLoading && activities.isEmpty)
 Text(
              'No activities available right now.',
              style: TextStyle(color: context.colors.ink.withValues(alpha: 0.70), fontSize: 13),
            )
          else
            for (var i = 0; i < activities.length; i++)
              _DailyActivityRow(
                item: activities[i],
                isLast: i == activities.length - 1,
                onTap: () => activities[i].isCompleted
                    ? onUndo(activities[i])
                    : onStart(activities[i]),
              ),
        ],
      ),
    );
  }
}

class _DailyActivityRow extends StatelessWidget {
  final UserDailyActivity item;
  final bool isLast;
  final VoidCallback onTap;

  const _DailyActivityRow({
    required this.item,
    required this.isLast,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final completedColor = context.colors.success;
    final completed = item.isCompleted;
    final accentColor = completed ? completedColor : context.colors.ink.withValues(alpha: 0.70);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: completed ? completedColor : Colors.transparent,
                border: Border.all(color: accentColor, width: 2),
              ),
              child: completed
                  ? const Icon(Icons.check, size: 11, color: Colors.black)
                  : null,
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 54,
                margin: const EdgeInsets.symmetric(vertical: 4),
                color: context.colors.ink.withValues(alpha: 0.24),
              ),
          ],
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
            child: Material(
              color: completed
                  ? completedColor.withValues(alpha: 0.16)
                  : context.colors.ink.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppCard.smallRadius),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppCard.smallRadius),
                onTap: onTap,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppCard.smallRadius),
                    border: Border.all(
                      color: completed
                          ? completedColor
                          : context.colors.ink.withValues(alpha: 0.14),
                      width: completed ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (item.activity.durationMinutes != null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  '${item.activity.durationMinutes} mins',
                                  style: TextStyle(
                                    color: accentColor,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            Text(
                              item.activity.title,
 style: TextStyle(
                                color: context.colors.ink,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (item.activity.description.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                item.activity.description,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: context.colors.ink.withValues(alpha: 0.68),
                                  fontSize: 12.5,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        completed
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        color: completed ? completedColor : context.colors.ink.withValues(alpha: 0.54),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}