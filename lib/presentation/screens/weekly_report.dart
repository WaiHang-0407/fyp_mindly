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

  Color _scoreLabelColor(int score) {
    if (score > 50) return context.colors.success;
    if (score == 50) return const Color(0xFFFFC56D);
    return context.colors.danger;
  }

  String _moodEmoji(int score) {
    if (score >= 70) return '😊';
    if (score >= 40) return '😐';
    return '☹️';
  }

  Color _moodBoxColor(int score) {
    if (score >= 70) return context.colors.success;
    if (score >= 40) return const Color(0xFFFFC56D);
    return context.colors.danger;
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

  String _weekSummary(List<DailyMoodData> data, String label) {
    final withData = data.where((d) => d.hasData).toList();
    if (withData.isEmpty) return 'No mood data yet for $label.';

    final average =
        withData.map((d) => d.score).reduce((a, b) => a + b) ~/
        withData.length;

    return 'Average mood $label: $average%.';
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

                    _MoodLineChartCard(
                      title: "This week's report — ${_rangeText(_thisWeekData)}",
                      data: _thisWeekData,
                      selectedDay: _selectedThisWeekDay,
                      onDaySelected: (day) {
                        setState(() => _selectedThisWeekDay = day);
                      },
                      summary: _weekSummary(_thisWeekData, 'this week'),
                      tooltipBuilder: _trendTooltip,
                      scoreLabelColor: _scoreLabelColor,
                      trailing: _comparison == null
                          ? null
                          : SizedBox(
                              width: 110,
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

                    _MoodLineChartCard(
                      title: 'Compared week',
                      data: _compareWeekData,
                      selectedDay: _selectedCompareDay,
                      onDaySelected: (day) {
                        setState(() => _selectedCompareDay = day);
                      },
                      summary: _weekSummary(_compareWeekData, 'that week'),
                      tooltipBuilder: _trendTooltip,
                      scoreLabelColor: _scoreLabelColor,
                    ),

                    const SizedBox(height: 28),

                    _MoodLineChartCard(
                      title: 'Mood trend',
                      data: _trendData,
                      selectedDay: _selectedTrendDay,
                      onDaySelected: (day) {
                        setState(() => _selectedTrendDay = day);
                      },
                      summary: _trendSummary(),
                      tooltipBuilder: _trendTooltip,
                      scoreLabelColor: _scoreLabelColor,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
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
                          Text(
                            _rangeText(_thisWeekData),
                            style: TextStyle(
                              color: context.colors.ink.withValues(alpha: 0.60),
                              fontSize: 12,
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

class _MoodLineChartCard extends StatelessWidget {
  final String title;
  final List<DailyMoodData> data;
  final DailyMoodData? selectedDay;
  final ValueChanged<DailyMoodData> onDaySelected;
  final String summary;
  final String Function(DailyMoodData day) tooltipBuilder;
  final Color Function(int score) scoreLabelColor;
  final Widget? trailing;

  const _MoodLineChartCard({
    required this.title,
    required this.data,
    required this.selectedDay,
    required this.onDaySelected,
    required this.summary,
    required this.tooltipBuilder,
    required this.scoreLabelColor,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppCard.decoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: context.colors.ink,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),

          const SizedBox(height: 16),

          Text(
            summary,
            style: TextStyle(
              color: context.colors.ink.withValues(alpha: 0.72),
              fontSize: 12.5,
              height: 1.4,
            ),
          ),

          const SizedBox(height: 14),

          Semantics(
            label: summary,
            child: SizedBox(
              height: 220,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: GestureDetector(
                      onTapDown: (details) {
                        if (data.isEmpty) return;

                        final localX = details.localPosition.dx.clamp(
                          0,
                          double.infinity,
                        );

                        final width =
                            MediaQuery.of(context).size.width - 56 - 28;

                        final index = ((localX / width) * (data.length - 1))
                            .round()
                            .clamp(0, data.length - 1);

                        onDaySelected(data[index]);
                      },
                      child: CustomPaint(
                        painter: _MoodTrendPainter(
                          data: data,
                          selectedDay: selectedDay,
                          colors: context.colors,
                        ),
                      ),
                    ),
                  ),

                  if (selectedDay != null)
                    Positioned(
                      top: 10,
                      right: 20,
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: context.colors.dialogSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: context.colors.ink.withValues(alpha: 0.24),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.18),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Text(
                          tooltipBuilder(selectedDay!),
                          style: TextStyle(
                            color: selectedDay!.hasData
                                ? scoreLabelColor(selectedDay!.score)
                                : context.colors.ink.withValues(alpha: 0.72),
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
      final bothHaveData = data[i].hasData && data[i + 1].hasData;
      final avgScore = ((data[i].score + data[i + 1].score) / 2).round();

      final paint = Paint()
        ..color = bothHaveData
            ? (avgScore >= 50 ? colors.success : colors.danger)
            : colors.ink.withValues(alpha: 0.24)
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
          ..color = data[i].score >= 50 ? colors.success : colors.danger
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
            ? colors.success
            : colors.danger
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
