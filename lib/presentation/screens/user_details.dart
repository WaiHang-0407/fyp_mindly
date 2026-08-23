import 'package:flutter/material.dart';

import '../../controllers/user_insights_controller.dart';
import '../../models/admin_user.dart';
import '../../models/daily_mood.dart';
import '../../models/patient_activity_log_entry.dart';
import '../../models/user_engagement_summary.dart';
import '../../models/user_mood_summary.dart';
import '../widgets/detail_view.dart';

Future<void> showUserDetailsDialog(BuildContext context, AdminUser user) {
  final controller = UserInsightsController();
  controller.loadInsights(user.id);

  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return DetailDialogShell(
        maxHeight: 780,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            return _UserDetailsContent(user: user, controller: controller);
          },
        ),
      );
    },
  ).whenComplete(controller.dispose);
}

class _UserDetailsContent extends StatelessWidget {
  const _UserDetailsContent({required this.user, required this.controller});

  final AdminUser user;
  final UserInsightsController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _PersonalInfoHeader(user: user),
        const SizedBox(height: 18),
        if (controller.isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (controller.errorMessage != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Text(
              controller.errorMessage!,
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontWeight: FontWeight.w700,
              ),
            ),
          )
        else ...[
          _EngagementSection(summary: controller.engagementSummary!),
          const SizedBox(height: 18),
          _EmotionalTrendSection(summary: controller.moodSummary!),
        ],
      ],
    );
  }
}

class _PersonalInfoHeader extends StatelessWidget {
  const _PersonalInfoHeader({required this.user});

  final AdminUser user;

  @override
  Widget build(BuildContext context) {
    final avatarUrl = user.avatarUrl;
    final hasImage = avatarUrl?.trim().isNotEmpty == true;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE7ECE9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: const Color(0xFFBFE8D8),
                backgroundImage: hasImage ? NetworkImage(avatarUrl!) : null,
                child: hasImage
                    ? null
                    : const Icon(
                        Icons.person_outline,
                        color: Color(0xFF14211D),
                        size: 28,
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 6,
                      children: [
                        Text(
                          user.displayName,
                          style: const TextStyle(
                            color: Color(0xFF17201D),
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        _StatusBadge(isActive: user.isActive),
                        _SubscriptionBadge(isSubscribed: user.isSubscribed),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      user.id,
                      style: const TextStyle(
                        color: Color(0xFF66736F),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              DetailPill(label: 'Role', value: user.role),
              DetailPill(label: 'Gender', value: user.gender ?? '-'),
              DetailPill(
                label: 'Age',
                value: user.age != null ? '${user.age}' : '-',
              ),
              DetailPill(label: 'Phone', value: user.phoneNo ?? '-'),
              DetailPill(label: 'Condition', value: user.condition ?? '-'),
              DetailPill(
                label: 'Favorite Animal',
                value: user.favAnimal ?? '-',
              ),
              DetailPill(
                label: 'Favorite Activity',
                value: user.favActivity ?? '-',
              ),
              DetailPill(label: 'Joined', value: _formatDate(user.createdAt)),
              if (user.isSubscribed)
                DetailPill(
                  label: 'Subscription until',
                  value: _formatDate(user.subscriptionExpiresAt),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EngagementSection extends StatelessWidget {
  const _EngagementSection({required this.summary});

  final UserEngagementSummary summary;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE7ECE9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(
                child: Text(
                  'Engagement',
                  style: TextStyle(
                    color: Color(0xFF17201D),
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              _EngagementLevelBadge(level: summary.engagementLevel),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            summary.lastActiveAt == null
                ? 'No recorded activity yet.'
                : 'Last active ${_formatRelativeDate(summary.lastActiveAt!)}',
            style: const TextStyle(color: Color(0xFF66736F), fontSize: 12),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _MetricTile(
                icon: Icons.article_outlined,
                label: 'Posts',
                value: summary.postsCount,
              ),
              _MetricTile(
                icon: Icons.chat_bubble_outline,
                label: 'Comments',
                value: summary.commentsCount,
              ),
              _MetricTile(
                icon: Icons.event_available_outlined,
                label: 'Activities joined',
                value: summary.activitiesJoinedCount,
              ),
              _MetricTile(
                icon: Icons.self_improvement_outlined,
                label: 'Daily activities done',
                value: summary.dailyActivitiesCompletedCount,
              ),
              _MetricTile(
                icon: Icons.bolt_outlined,
                label: 'Actions (30d)',
                value: summary.recentActionsCount,
              ),
            ],
          ),
          if (summary.recentLogs.isNotEmpty) ...[
            const SizedBox(height: 18),
            const Text(
              'Recent activity',
              style: TextStyle(
                color: Color(0xFF66736F),
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            for (final log in summary.recentLogs) _ActivityLogRow(log: log),
          ],
        ],
      ),
    );
  }
}

class _EmotionalTrendSection extends StatelessWidget {
  const _EmotionalTrendSection({required this.summary});

  final UserMoodSummary summary;

  @override
  Widget build(BuildContext context) {
    final latest = summary.latest;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE7ECE9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Emotional Status & Trend',
                  style: TextStyle(
                    color: Color(0xFF17201D),
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              _TrendBadge(direction: summary.trendDirection),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Based on daily mood check-ins over the last 30 days.',
            style: TextStyle(color: Color(0xFF66736F), fontSize: 12),
          ),
          const SizedBox(height: 16),
          if (summary.entries.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'No mood check-ins in the last 30 days.',
                  style: TextStyle(
                    color: Color(0xFF66736F),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            )
          else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (latest != null)
                  _MoodBadge(mood: latest.mood, score: latest.score),
                const SizedBox(width: 10),
                if (latest != null)
                  Text(
                    'Most recent check-in · ${_formatShortDate(latest.moodDate)}',
                    style: const TextStyle(
                      color: Color(0xFF66736F),
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            _MoodTrendChart(entries: summary.entries),
          ],
        ],
      ),
    );
  }
}

class _MoodTrendChart extends StatelessWidget {
  const _MoodTrendChart({required this.entries});

  /// Ordered ascending by date.
  final List<DailyMood> entries;

  static const _chartHeight = 140.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final points = <Offset>[];
        for (var i = 0; i < entries.length; i++) {
          final x = entries.length == 1
              ? width / 2
              : width * (i / (entries.length - 1));
          final y = _chartHeight - (_chartHeight * (entries[i].score / 100));
          points.add(Offset(x, y));
        }

        return SizedBox(
          height: _chartHeight + 26,
          width: double.infinity,
          child: Stack(
            children: [
              SizedBox(
                height: _chartHeight,
                width: double.infinity,
                child: CustomPaint(painter: _MoodTrendPainter(points: points)),
              ),
              for (var i = 0; i < entries.length; i++)
                Positioned(
                  left: points[i].dx - 9,
                  top: points[i].dy - 9,
                  child: Tooltip(
                    message:
                        '${_formatShortDate(entries[i].moodDate)} · ${entries[i].mood}',
                    child: const SizedBox(width: 18, height: 18),
                  ),
                ),
              Positioned(
                left: 0,
                right: 0,
                top: _chartHeight + 6,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _formatShortDate(entries.first.moodDate),
                      style: _axisStyle,
                    ),
                    if (entries.length > 2)
                      Text(
                        _formatShortDate(entries[entries.length ~/ 2].moodDate),
                        style: _axisStyle,
                      ),
                    Text(
                      _formatShortDate(entries.last.moodDate),
                      style: _axisStyle,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  static const _axisStyle = TextStyle(color: Color(0xFF9AA7A2), fontSize: 10);
}

class _MoodTrendPainter extends CustomPainter {
  _MoodTrendPainter({required this.points});

  final List<Offset> points;

  static const _lineColor = Color(0xFF1F7A64);
  static const _gridColor = Color(0xFFE7ECE9);

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = _gridColor
      ..strokeWidth = 1;
    for (final fraction in [0.25, 0.5, 0.75]) {
      final y = size.height * (1 - fraction);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    if (points.isEmpty) return;

    if (points.length == 1) {
      canvas.drawCircle(points.first, 4, Paint()..color = _lineColor);
      return;
    }

    final linePaint = Paint()
      ..color = _lineColor
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(path, linePaint);

    final dotFillPaint = Paint()..color = _lineColor;
    final dotRingPaint = Paint()..color = Colors.white;
    for (final point in points) {
      canvas.drawCircle(point, 4, dotRingPaint);
      canvas.drawCircle(point, 3, dotFillPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MoodTrendPainter oldDelegate) {
    return oldDelegate.points != points;
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.isActive});

  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isActive ? const Color(0xFFE8F3EF) : const Color(0xFFF4EDEA),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        isActive ? 'Active' : 'Deactivated',
        style: TextStyle(
          color: isActive ? const Color(0xFF1F7A64) : const Color(0xFF8A4B38),
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _SubscriptionBadge extends StatelessWidget {
  const _SubscriptionBadge({required this.isSubscribed});

  final bool isSubscribed;

  @override
  Widget build(BuildContext context) {
    if (!isSubscribed) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF3FF),
        borderRadius: BorderRadius.circular(999),
      ),
      child: const Text(
        'Subscribed',
        style: TextStyle(
          color: Color(0xFF4256A6),
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 140,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FBF9),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE7ECE9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: const Color(0xFF1F7A64)),
          const SizedBox(height: 8),
          Text(
            '$value',
            style: const TextStyle(
              color: Color(0xFF17201D),
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(color: Color(0xFF66736F), fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _EngagementLevelBadge extends StatelessWidget {
  const _EngagementLevelBadge({required this.level});

  final String level;

  @override
  Widget build(BuildContext context) {
    final Color color;
    final Color background;
    switch (level) {
      case 'High':
        color = const Color(0xFF1F7A55);
        background = const Color(0xFFE5F6EF);
        break;
      case 'Moderate':
        color = const Color(0xFF4256A6);
        background = const Color(0xFFEFF3FF);
        break;
      case 'Low':
        color = const Color(0xFF8A5A00);
        background = const Color(0xFFFFF3CD);
        break;
      default:
        color = const Color(0xFF66736F);
        background = const Color(0xFFF1F5F3);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        level,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _TrendBadge extends StatelessWidget {
  const _TrendBadge({required this.direction});

  final String direction;

  @override
  Widget build(BuildContext context) {
    final IconData icon;
    final Color color;
    final Color background;
    switch (direction) {
      case 'Rising':
        icon = Icons.trending_up;
        color = const Color(0xFF1F7A55);
        background = const Color(0xFFE5F6EF);
        break;
      case 'Falling':
        icon = Icons.trending_down;
        color = const Color(0xFFB3261E);
        background = const Color(0xFFFFECEC);
        break;
      case 'Stable':
        icon = Icons.trending_flat;
        color = const Color(0xFF66736F);
        background = const Color(0xFFF1F5F3);
        break;
      default:
        icon = Icons.help_outline;
        color = const Color(0xFF66736F);
        background = const Color(0xFFF1F5F3);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            direction,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _MoodBadge extends StatelessWidget {
  const _MoodBadge({required this.mood, required this.score});

  final String mood;
  final int score;

  @override
  Widget build(BuildContext context) {
    final Color color;
    final Color background;
    if (score >= 70) {
      color = const Color(0xFF1F7A55);
      background = const Color(0xFFE5F6EF);
    } else if (score >= 40) {
      color = const Color(0xFF8A5A00);
      background = const Color(0xFFFFF3CD);
    } else {
      color = const Color(0xFFB3261E);
      background = const Color(0xFFFFECEC);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        mood,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _ActivityLogRow extends StatelessWidget {
  const _ActivityLogRow({required this.log});

  final PatientActivityLogEntry log;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          const Icon(Icons.circle, size: 6, color: Color(0xFF9AA7A2)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              log.displayAction,
              style: const TextStyle(
                color: Color(0xFF17201D),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            _formatRelativeDate(log.createdAt),
            style: const TextStyle(color: Color(0xFF66736F), fontSize: 11),
          ),
        ],
      ),
    );
  }
}

String _formatDate(DateTime? value) {
  if (value == null) return '-';
  final day = value.day.toString().padLeft(2, '0');
  final month = value.month.toString().padLeft(2, '0');
  return '$day/$month/${value.year}';
}

String _formatShortDate(DateTime value) {
  const months = [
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
  return '${value.day} ${months[value.month - 1]}';
}

String _formatRelativeDate(DateTime value) {
  final difference = DateTime.now().difference(value);
  if (difference.inMinutes < 1) return 'just now';
  if (difference.inMinutes < 60) return '${difference.inMinutes}m ago';
  if (difference.inHours < 24) return '${difference.inHours}h ago';
  if (difference.inDays < 7) return '${difference.inDays}d ago';
  return _formatDate(value);
}
