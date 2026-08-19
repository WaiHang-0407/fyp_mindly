import 'package:flutter/material.dart';

import '../../../controllers/weekly_report_controller.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/gradient_background.dart';

class WeeklyReportPage extends StatefulWidget {
  const WeeklyReportPage({super.key});

  @override
  State<WeeklyReportPage> createState() => _WeeklyReportPageState();
}

class _WeeklyReportPageState extends State<WeeklyReportPage> {
  final WeeklyReportController _controller = WeeklyReportController();

  bool _isInitialLoading = true;
  bool _isUpdating = false;

  List<DailyMoodData> _thisWeekData = [];
  List<DailyMoodData> _compareWeekData = [];
  List<DailyMoodData> _trendData = [];

  WeeklyComparisonData? _comparison;
  WeeklyActivitySummary? _activitySummary;

  DailyMoodData? _selectedThisWeekDay;
  DailyMoodData? _selectedCompareDay;
  DailyMoodData? _selectedTrendDay;

  DateTime? _compareStartDate;
  DateTime? _compareEndDate;

  int _trendDays = 7;

  @override
  void initState() {
    super.initState();
    _loadWeeklyData();
  }

  Future<void> _loadWeeklyData() async {
    final report = await _controller.getWeeklyReportData(
      compareStartDate: _compareStartDate,
      trendDays: _trendDays,
    );

    if (!mounted) return;

    setState(() {
      _thisWeekData = report.thisWeekData;
      _compareWeekData = report.compareWeekData;
      _trendData = report.trendData;
      _comparison = report.comparison;
      _activitySummary = report.activitySummary;
      _compareStartDate = report.compareStartDate;
      _compareEndDate = report.compareEndDate;
      _isInitialLoading = false;
    });
  }

  Future<void> _changeCompareWeek(int offsetDays) async {
    if (_compareStartDate == null || _isUpdating) return;

    setState(() {
      _isUpdating = true;
      _selectedCompareDay = null;
      _compareStartDate = _compareStartDate!.add(Duration(days: offsetDays));
    });

    await _loadWeeklyData();

    if (mounted) setState(() => _isUpdating = false);
  }

  bool _canGoForwardCompareWeek() {
    if (_compareStartDate == null) return false;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final thisMonday = today.subtract(Duration(days: today.weekday - 1));
    final latestAllowedCompareStart = thisMonday.subtract(
      const Duration(days: 7),
    );

    return _compareStartDate!.isBefore(latestAllowedCompareStart);
  }

  Future<void> _changeTrendDays(int days) async {
    if (_isUpdating) return;

    setState(() {
      _trendDays = days;
      _isUpdating = true;
      _selectedTrendDay = null;
    });

    await _loadWeeklyData();

    if (mounted) setState(() => _isUpdating = false);
  }

  String _rangeText(List<DailyMoodData> data) {
    if (data.isEmpty) return '';

    final start = data.first.date.day;
    final end = data.last.date.day;

    const months = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    final month = months[data.first.date.month];
    return '$start - $end $month';
  }

  String _compareRangeText() {
    if (_compareStartDate == null || _compareEndDate == null) return '';
    return '${_compareStartDate!.day} - ${_compareEndDate!.day} ${_monthShort(_compareEndDate!.month)}';
  }

  String _monthShort(int month) {
    const months = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return months[month];
  }

  Color _barColor(int score) {
    if (score > 50) return const Color(0xFF9EF6B0);
    if (score == 50) return const Color(0xFFFFC56D);
    return const Color(0xFFE55151);
  }

  String _scoreLabel(DailyMoodData day) {
    if (!day.hasData) return 'No entry';
    if (day.score > 50) return '${day.score}% positive';
    if (day.score == 50) return '${day.score}% neutral';
    return '${day.score}% negative';
  }

  Color _scoreLabelColor(int score) {
    if (score > 50) return const Color(0xFF64F58D);
    if (score == 50) return const Color(0xFFFFC56D);
    return const Color(0xFFFF6B6B);
  }

  String _moodEmoji(int score) {
    if (score >= 70) return '😊';
    if (score >= 40) return '😐';
    return '☹️';
  }

  Color _moodBoxColor(int score) {
    if (score >= 70) return const Color(0xFF9EF6B0);
    if (score >= 40) return const Color(0xFFFFC56D);
    return const Color(0xFFFF6B6B);
  }

  String _trendSummary() {
    final withData = _trendData.where((d) => d.hasData).toList();
    if (withData.isEmpty) {
      return 'No mood data yet for the last $_trendDays days.';
    }

    final average =
        withData.map((d) => d.score).reduce((a, b) => a + b) ~/
        withData.length;

    var direction = 'stable';
    if (withData.length >= 4) {
      final midpoint = withData.length ~/ 2;
      final firstHalf = withData.sublist(0, midpoint);
      final secondHalf = withData.sublist(midpoint);
      final firstAvg =
          firstHalf.map((d) => d.score).reduce((a, b) => a + b) ~/
          firstHalf.length;
      final secondAvg =
          secondHalf.map((d) => d.score).reduce((a, b) => a + b) ~/
          secondHalf.length;

      if (secondAvg - firstAvg >= 5) {
        direction = 'rising';
      } else if (firstAvg - secondAvg >= 5) {
        direction = 'falling';
      }
    }

    return 'Average mood over the last $_trendDays days: $average%. Trend is $direction.';
  }

  String _trendTooltip(DailyMoodData day) {
    final dateLabel = '${day.dayLabel}, ${_monthShort(day.date.month)} ${day.date.day}';
    if (!day.hasData) return '$dateLabel\nNo entry';
    return '$dateLabel\n${_moodEmoji(day.score)} ${day.mood} (${day.score}%)';
  }

  @override
  Widget build(BuildContext context) {
    return GradientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: _isInitialLoading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(28, 12, 28, 100),
                  children: [
                    IconButton(
                      alignment: Alignment.centerLeft,
                      padding: EdgeInsets.zero,
                      onPressed: () => Navigator.pop(context),
                      icon: Image.asset(
                        'assets/images/back.png',
                        height: 24,
                        width: 24,
                      ),
                    ),

                    const SizedBox(height: 4),

 Text(
                      'Weekly report',
                      style: TextStyle(
                        color: context.colors.ink,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 28),

                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
 Expanded(
                          child: Text(
                            "This week's report!",
                            style: TextStyle(
                              color: context.colors.ink,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (_comparison != null)
                          SizedBox(
                            width: 125,
                            child: Text(
                              _comparison!.message,
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                color: _comparison!.color,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    _MoodBarChart(
                      title: _rangeText(_thisWeekData),
                      data: _thisWeekData,
                      selectedDay: _selectedThisWeekDay,
                      onDayTap: (day) {
                        setState(() {
                          _selectedThisWeekDay = day;
                        });
                      },
                      barColor: _barColor,
                      scoreLabel: _scoreLabel,
                      scoreLabelColor: _scoreLabelColor,
                    ),

                    const SizedBox(height: 28),

                    _CompareHeader(
                      rangeText: _compareRangeText(),
                      onPrevious: () => _changeCompareWeek(-7),
                      onNext: _canGoForwardCompareWeek()
                          ? () => _changeCompareWeek(7)
                          : null,
                      isBusy: _isUpdating,
                    ),

                    const SizedBox(height: 12),

                    _MoodBarChart(
                      title: 'Compared week',
                      data: _compareWeekData,
                      selectedDay: _selectedCompareDay,
                      onDayTap: (day) {
                        setState(() {
                          _selectedCompareDay = day;
                        });
                      },
                      barColor: _barColor,
                      scoreLabel: _scoreLabel,
                      scoreLabelColor: _scoreLabelColor,
                    ),

                    const SizedBox(height: 28),

                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: AppCard.decoration(context, ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
 Text(
                            'Mood history',
                            style: TextStyle(
                              color: context.colors.ink,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: _thisWeekData.map((day) {
                              return Container(
                                width: 42,
                                height: 70,
                                decoration: BoxDecoration(
                                  color: day.hasData
                                      ? _moodBoxColor(day.score)
                                      : const Color(0xFFD9DDE3),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      day.hasData ? _moodEmoji(day.score) : '–',
                                      style: const TextStyle(fontSize: 20),
                                    ),
                                    const SizedBox(height: 6),
                                    Column(
                                      children: [
                                        Text(
                                          day.dayLabel,
                                          style: const TextStyle(
                                            color: Color(0xFF0C3154),
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${day.date.day}',
                                          style: const TextStyle(
                                            color: Color(0xFF0C3154),
                                            fontSize: 9,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 28),

                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: AppCard.decoration(context, ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
 Expanded(
                                child: Text(
                                  'Mood trend',
                                  style: TextStyle(
                                    color: context.colors.ink,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              if (_isUpdating)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: context.colors.ink.withValues(
                                        alpha: 0.54,
                                      ),
                                    ),
                                  ),
                                ),
                              _TrendRangeButton(
                                text: '7d',
                                selected: _trendDays == 7,
                                enabled: !_isUpdating,
                                onTap: () => _changeTrendDays(7),
                              ),
                              const SizedBox(width: 6),
                              _TrendRangeButton(
                                text: '14d',
                                selected: _trendDays == 14,
                                enabled: !_isUpdating,
                                onTap: () => _changeTrendDays(14),
                              ),
                              const SizedBox(width: 6),
                              _TrendRangeButton(
                                text: '28d',
                                selected: _trendDays == 28,
                                enabled: !_isUpdating,
                                onTap: () => _changeTrendDays(28),
                              ),
                            ],
                          ),

                          const SizedBox(height: 16),

                          Text(
                            _trendSummary(),
                            style: TextStyle(
                              color: context.colors.ink.withValues(alpha: 0.72),
                              fontSize: 12.5,
                              height: 1.4,
                            ),
                          ),

                          const SizedBox(height: 14),

                          Semantics(
                            label: _trendSummary(),
                            child: SizedBox(
                            height: 220,
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: GestureDetector(
                                    onTapDown: (details) {
                                      final box = context.findRenderObject();
                                      if (box == null) return;

                                      final localX = details.localPosition.dx
                                          .clamp(0, double.infinity);

                                      if (_trendData.isEmpty) return;

                                      final width =
                                          MediaQuery.of(context).size.width -
                                          56 -
                                          28;

                                      final index =
                                          ((localX / width) *
                                                  (_trendData.length - 1))
                                              .round()
                                              .clamp(0, _trendData.length - 1);

                                      setState(() {
                                        _selectedTrendDay = _trendData[index];
                                      });
                                    },
                                    child: CustomPaint(
                                      painter: _MoodTrendPainter(
                                        data: _trendData,
                                        selectedDay: _selectedTrendDay,
                                        colors: context.colors,
                                      ),
                                    ),
                                  ),
                                ),

                                if (_selectedTrendDay != null)
                                  Positioned(
                                    top: 10,
                                    right: 20,
                                    child: Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: const Color(0xDD1A2340),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: context.colors.ink.withValues(alpha: 0.24),
                                        ),
                                      ),
                                      child: Text(
                                        _trendTooltip(_selectedTrendDay!),
                                        style: TextStyle(
                                          color: _selectedTrendDay!.hasData
                                              ? _scoreLabelColor(
                                                  _selectedTrendDay!.score,
                                                )
                                              : context.colors.ink.withValues(
                                                  alpha: 0.54,
                                                ),
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            ),
                          ),

                          const SizedBox(height: 8),

                          Center(
                            child: Text(
                              'Tap on the line to view date and mood',
                              style: TextStyle(
                                color: context.colors.ink.withValues(alpha: 0.72),
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (_activitySummary != null) ...[
                      const SizedBox(height: 28),
                      _WeeklyActivitySummaryCard(summary: _activitySummary!),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

class _WeeklyActivitySummaryCard extends StatelessWidget {
  final WeeklyActivitySummary summary;

  const _WeeklyActivitySummaryCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppCard.decoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "This week's activity",
            style: TextStyle(
              color: context.colors.ink,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Separate from your mood — how much you engaged this week.',
            style: TextStyle(
              color: context.colors.ink.withValues(alpha: 0.60),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _activityStat(
                  context,
                  icon: Icons.check_circle_outline,
                  value: summary.completedDailyActivities,
                  label: summary.completedDailyActivities == 1
                      ? 'Activity completed'
                      : 'Activities completed',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _activityStat(
                  context,
                  icon: Icons.groups_outlined,
                  value: summary.communityActivitiesJoined,
                  label: summary.communityActivitiesJoined == 1
                      ? 'Community activity joined'
                      : 'Community activities joined',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _activityStat(
    BuildContext context, {
    required IconData icon,
    required int value,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.colors.ink.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: context.colors.accent, size: 20),
          const SizedBox(height: 10),
          Text(
            '$value',
            style: TextStyle(
              color: context.colors.ink,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: context.colors.ink.withValues(alpha: 0.62),
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _CompareHeader extends StatelessWidget {
  final String rangeText;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;
  final bool isBusy;

  const _CompareHeader({
    required this.rangeText,
    required this.onPrevious,
    required this.onNext,
    required this.isBusy,
  });

  @override
  Widget build(BuildContext context) {
    final canGoNext = !isBusy && onNext != null;

    return Row(
      children: [
 Expanded(
          child: Text(
            'Compare with another week',
            style: TextStyle(
              color: context.colors.ink,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        if (isBusy)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: context.colors.ink.withValues(alpha: 0.54),
              ),
            ),
          ),
        IconButton(
          onPressed: isBusy ? null : onPrevious,
          icon: Icon(
            Icons.chevron_left,
            color: isBusy
                ? context.colors.ink.withValues(alpha: 0.24)
                : context.colors.ink,
          ),
        ),
        Text(
          rangeText,
 style: TextStyle(
            color: context.colors.ink,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        IconButton(
          onPressed: canGoNext ? onNext : null,
          icon: Icon(
            Icons.chevron_right,
            color: canGoNext
                ? context.colors.ink
                : context.colors.ink.withValues(alpha: 0.24),
          ),
        ),
      ],
    );
  }
}

class _MoodBarChart extends StatelessWidget {
  final String title;
  final List<DailyMoodData> data;
  final DailyMoodData? selectedDay;
  final Function(DailyMoodData day) onDayTap;
  final Color Function(int score) barColor;
  final String Function(DailyMoodData day) scoreLabel;
  final Color Function(int score) scoreLabelColor;

  const _MoodBarChart({
    required this.title,
    required this.data,
    required this.selectedDay,
    required this.onDayTap,
    required this.barColor,
    required this.scoreLabel,
    required this.scoreLabelColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 240,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      decoration: AppCard.decoration(context, ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            title,
            style: TextStyle(
              color: context.colors.ink.withValues(alpha: 0.85),
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: data.map((day) {
                final height = 35 + (day.score * 1.15);
                final isSelected = selectedDay?.date == day.date;
                final fillColor = day.hasData
                    ? barColor(day.score)
                    : context.colors.ink.withValues(alpha: 0.16);

                return GestureDetector(
                  onTap: () => onDayTap(day),
                  child: SizedBox(
                    width: 36,
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.bottomCenter,
                      children: [
                        Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Container(
                              width: isSelected ? 18 : 14,
                              height: 145,
                              decoration: BoxDecoration(
                                color: context.colors.ink.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(20),
                                border: isSelected
                                    ? Border.all(color: context.colors.ink, width: 2)
                                    : null,
                              ),
                              alignment: Alignment.bottomCenter,
                              child: Container(
                                width: isSelected ? 18 : 14,
                                height: height.clamp(20, 145),
                                decoration: BoxDecoration(
                                  color: fillColor,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${day.dayLabel}\n${day.date.day}',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: context.colors.ink.withValues(alpha: 0.72),
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        if (isSelected)
                          Positioned(
                            top: 8,
                            right: -26,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xDD1A2340),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: context.colors.ink.withValues(alpha: 0.24)),
                              ),
                              child: Text(
                                scoreLabel(day),
                                style: TextStyle(
                                  color: day.hasData
                                      ? scoreLabelColor(day.score)
                                      : context.colors.ink.withValues(
                                          alpha: 0.54,
                                        ),
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrendRangeButton extends StatelessWidget {
  final String text;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  const _TrendRangeButton({
    required this.text,
    required this.selected,
    this.enabled = true,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: selected || !enabled ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: context.colors.ink.withValues(alpha: selected ? 0.28 : 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: context.colors.ink.withValues(
              alpha: !enabled ? 0.4 : (selected ? 1 : 0.72),
            ),
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}

class _MoodTrendPainter extends CustomPainter {
  final List<DailyMoodData> data;
  final DailyMoodData? selectedDay;
  final AppColors colors;

  _MoodTrendPainter({
    required this.data,
    required this.selectedDay,
    required this.colors,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    final leftPadding = 34.0;
    final bottomPadding = 28.0;
    final topPadding = 12.0;
    final chartWidth = size.width - leftPadding - 8;
    final chartHeight = size.height - bottomPadding - topPadding;

    final axisPaint = Paint()
      ..color = colors.ink.withValues(alpha: 0.54)
      ..strokeWidth = 1;

    final gridPaint = Paint()
      ..color = colors.ink.withValues(alpha: 0.24)
      ..strokeWidth = 1;

    canvas.drawLine(
      Offset(leftPadding, topPadding),
      Offset(leftPadding, topPadding + chartHeight),
      axisPaint,
    );

    canvas.drawLine(
      Offset(leftPadding, topPadding + chartHeight),
      Offset(leftPadding + chartWidth, topPadding + chartHeight),
      axisPaint,
    );

    for (int i = 0; i < 3; i++) {
      final y = topPadding + (chartHeight / 2) * i;
      canvas.drawLine(
        Offset(leftPadding, y),
        Offset(leftPadding + chartWidth, y),
        gridPaint,
      );
    }

    _drawText(canvas, '😊', Offset(2, topPadding - 4), 18);
    _drawText(canvas, '😐', Offset(2, topPadding + chartHeight / 2 - 10), 18);
    _drawText(canvas, '☹️', Offset(2, topPadding + chartHeight - 18), 18);

    final points = <Offset>[];

    for (int i = 0; i < data.length; i++) {
      final x = leftPadding + (chartWidth / (data.length - 1)) * i;
      final y =
          topPadding + chartHeight - ((data[i].score / 100) * chartHeight);
      points.add(Offset(x, y));
    }

    for (int i = 0; i < points.length - 1; i++) {
      if (!data[i].hasData || !data[i + 1].hasData) continue;

      final avgScore = ((data[i].score + data[i + 1].score) / 2).round();

      final paint = Paint()
        ..color = avgScore >= 50
            ? const Color(0xFF9EF6B0)
            : const Color(0xFFFF6B6B)
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke;

      canvas.drawLine(points[i], points[i + 1], paint);
    }

    for (int i = 0; i < points.length; i++) {
      final isSelected = selectedDay?.date == data[i].date;
      if (isSelected) continue;

      if (!data[i].hasData) {
        final noDataPaint = Paint()
          ..color = colors.ink.withValues(alpha: 0.3)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(points[i], 3, noDataPaint);
      } else {
        final dotPaint = Paint()
          ..color = data[i].score >= 50
              ? const Color(0xFF9EF6B0)
              : const Color(0xFFFF6B6B)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(points[i], 4, dotPaint);
      }
    }

    for (int i = 0; i < points.length; i++) {
      final isSelected = selectedDay?.date == data[i].date;

      if (!isSelected) continue;

      final selectedPaint = Paint()
        ..color = colors.ink
        ..strokeWidth = 1;

      canvas.drawLine(
        Offset(points[i].dx, topPadding),
        Offset(points[i].dx, topPadding + chartHeight),
        selectedPaint,
      );

      final pointPaint = Paint()
        ..color = !data[i].hasData
            ? colors.ink.withValues(alpha: 0.4)
            : data[i].score >= 50
            ? const Color(0xFF9EF6B0)
            : const Color(0xFFFF6B6B)
        ..style = PaintingStyle.fill;

      canvas.drawCircle(points[i], 6, pointPaint);

      final outlinePaint = Paint()
        ..color = colors.ink
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke;

      canvas.drawCircle(points[i], 6, outlinePaint);
    }

    final labelStep = data.length <= 7 ? 1 : (data.length / 4).ceil();

    for (int i = 0; i < data.length; i += labelStep) {
      final point = points[i];
      _drawText(
        canvas,
        '${data[i].date.day}/${data[i].date.month}',
        Offset(point.dx - 14, topPadding + chartHeight + 8),
        10,
      );
    }
  }

  void _drawText(Canvas canvas, String text, Offset offset, double size) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: colors.ink.withValues(alpha: 0.72),
          fontSize: size,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    );

    textPainter.layout();
    textPainter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _MoodTrendPainter oldDelegate) {
    return oldDelegate.data != data || oldDelegate.selectedDay != selectedDay;
  }
}
