import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/daily_mood.dart';
import '../models/journal.dart';
import '../repositories/daily_mood_repository.dart';
import '../repositories/journal_table_repository.dart';

class DailyMoodData {
  final DateTime date;
  final String dayLabel;
  final int score;
  final String mood;
  final bool hasData;
  final String source; // 'journal' | 'checkin' | 'none'

  DailyMoodData({
    required this.date,
    required this.dayLabel,
    required this.score,
    required this.mood,
    required this.hasData,
    required this.source,
  });
}

class WeeklyComparisonData {
  final String message;
  final Color color;

  WeeklyComparisonData({required this.message, required this.color});
}

class WeeklyActivitySummary {
  final int completedDailyActivities;
  final int communityActivitiesJoined;

  WeeklyActivitySummary({
    required this.completedDailyActivities,
    required this.communityActivitiesJoined,
  });
}

class WeeklyReportData {
  final List<DailyMoodData> thisWeekData;
  final List<DailyMoodData> compareWeekData;
  final List<DailyMoodData> trendData;
  final WeeklyComparisonData comparison;
  final WeeklyActivitySummary activitySummary;
  final DateTime compareStartDate;
  final DateTime compareEndDate;

  WeeklyReportData({
    required this.thisWeekData,
    required this.compareWeekData,
    required this.trendData,
    required this.comparison,
    required this.activitySummary,
    required this.compareStartDate,
    required this.compareEndDate,
  });
}

class WeeklyReportController {
  final JournalTableRepository _journalRepo = JournalTableRepository();
  final DailyMoodRepository _dailyMoodRepo = DailyMoodRepository();
  final supabase = Supabase.instance.client;

  String? get currentUserId => supabase.auth.currentUser?.id;

  Future<WeeklyReportData> getWeeklyReportData({
    DateTime? compareStartDate,
    int trendDays = 7,
  }) async {
    final userId = currentUserId;

    if (userId == null) {
      final now = DateTime.now();
      return WeeklyReportData(
        thisWeekData: [],
        compareWeekData: [],
        trendData: [],
        comparison: WeeklyComparisonData(
          message: 'No user found',
          color: Colors.white,
        ),
        activitySummary: WeeklyActivitySummary(
          completedDailyActivities: 0,
          communityActivitiesJoined: 0,
        ),
        compareStartDate: now,
        compareEndDate: now,
      );
    }

    final journals = await _journalRepo.getJournals(userId);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final thisMonday = today.subtract(Duration(days: today.weekday - 1));
    final lastMonday = thisMonday.subtract(const Duration(days: 7));

    final compareStart = compareStartDate ?? lastMonday;
    final compareEnd = compareStart.add(const Duration(days: 6));
    final trendStart = today.subtract(Duration(days: trendDays - 1));

    final overallStart = [
      thisMonday,
      compareStart,
      trendStart,
    ].reduce((a, b) => a.isBefore(b) ? a : b);
    final overallEnd = [
      thisMonday.add(const Duration(days: 6)),
      compareEnd,
      today,
    ].reduce((a, b) => a.isAfter(b) ? a : b);

    final moodCheckIns = await _dailyMoodRepo.getMoodsBetween(
      patientId: userId,
      startDate: overallStart,
      endDate: overallEnd,
    );
    final moodCheckInByDate = {
      for (final checkIn in moodCheckIns) _dateKey(checkIn.moodDate): checkIn,
    };

    final thisWeekData = _buildDailyMoodData(
      thisMonday,
      7,
      journals,
      moodCheckInByDate,
    );
    final compareWeekData = _buildDailyMoodData(
      compareStart,
      7,
      journals,
      moodCheckInByDate,
    );
    final trendData = _buildDailyMoodData(
      trendStart,
      trendDays,
      journals,
      moodCheckInByDate,
    );

    final thisWeekAvg = _averageDailyScore(thisWeekData);
    final compareAvg = _averageDailyScore(compareWeekData);

    final activitySummary = await _getActivitySummary(
      userId: userId,
      weekStart: thisMonday,
      weekEnd: thisMonday.add(const Duration(days: 6)),
    );

    return WeeklyReportData(
      thisWeekData: thisWeekData,
      compareWeekData: compareWeekData,
      trendData: trendData,
      comparison: _buildComparison(thisWeekAvg, compareAvg),
      activitySummary: activitySummary,
      compareStartDate: compareStart,
      compareEndDate: compareEnd,
    );
  }

  Future<WeeklyActivitySummary> _getActivitySummary({
    required String userId,
    required DateTime weekStart,
    required DateTime weekEnd,
  }) async {
    final rangeEnd = weekEnd.add(const Duration(days: 1));

    try {
      final completedActivities = await supabase
          .from('user_daily_activities')
          .select('id')
          .eq('patient_id', userId)
          .eq('is_completed', true)
          .gte('completed_at', weekStart.toIso8601String())
          .lt('completed_at', rangeEnd.toIso8601String());

      final registrations = await supabase
          .from('activity_registrations')
          .select('id')
          .eq('patient_id', userId)
          .or('is_cancelled.is.null,is_cancelled.eq.false')
          .gte('created_at', weekStart.toIso8601String())
          .lt('created_at', rangeEnd.toIso8601String());

      return WeeklyActivitySummary(
        completedDailyActivities: (completedActivities as List).length,
        communityActivitiesJoined: (registrations as List).length,
      );
    } catch (e) {
      debugPrint('Get weekly activity summary error: $e');
      return WeeklyActivitySummary(
        completedDailyActivities: 0,
        communityActivitiesJoined: 0,
      );
    }
  }

  List<DailyMoodData> _buildDailyMoodData(
    DateTime startDate,
    int days,
    List<JournalModel> journals,
    Map<String, DailyMood> moodCheckInByDate,
  ) {
    return List.generate(days, (index) {
      final date = DateTime(
        startDate.year,
        startDate.month,
        startDate.day + index,
      );

      final dayJournals = journals.where((journal) {
        final createdAt = journal.createdAt?.toLocal();
        if (createdAt == null) return false;

        return createdAt.year == date.year &&
            createdAt.month == date.month &&
            createdAt.day == date.day;
      }).toList();

      if (dayJournals.isNotEmpty) {
        final scores = dayJournals
            .map((j) => _emotionScore(j.emotion))
            .toList();
        final average = scores.reduce((a, b) => a + b) ~/ scores.length;

        return DailyMoodData(
          date: date,
          dayLabel: _dayLabel(date.weekday),
          score: average,
          mood: _scoreToMood(average),
          hasData: true,
          source: 'journal',
        );
      }

      final checkIn = moodCheckInByDate[_dateKey(date)];
      if (checkIn != null) {
        final score = _dailyMoodScore(checkIn.mood);
        return DailyMoodData(
          date: date,
          dayLabel: _dayLabel(date.weekday),
          score: score,
          mood: checkIn.mood,
          hasData: true,
          source: 'checkin',
        );
      }

      return DailyMoodData(
        date: date,
        dayLabel: _dayLabel(date.weekday),
        score: 50,
        mood: 'No entry',
        hasData: false,
        source: 'none',
      );
    });
  }

  int _dailyMoodScore(String mood) {
    switch (mood.toLowerCase()) {
      case 'happy':
        return 90;
      case 'energetic':
        return 85;
      case 'calm':
        return 75;
      case 'fine':
        return 55;
      case 'low':
        return 25;
      default:
        return 50;
    }
  }

  String _dateKey(DateTime value) {
    final local = value.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '${local.year}-$month-$day';
  }

  int _averageDailyScore(List<DailyMoodData> data) {
    final withData = data.where((d) => d.hasData).toList();
    if (withData.isEmpty) return 50;
    return withData.map((e) => e.score).reduce((a, b) => a + b) ~/
        withData.length;
  }

  WeeklyComparisonData _buildComparison(int thisWeekAvg, int compareAvg) {
    final difference = thisWeekAvg - compareAvg;

    if (difference.abs() < 5) {
      return WeeklyComparisonData(
        message: 'Mood stayed stable',
        color: const Color(0xFFFFC56D),
      );
    }

    final percentage = ((difference.abs() / compareAvg) * 100).round();

    if (difference > 0) {
      return WeeklyComparisonData(
        message: '$percentage% happier than selected week!',
        color: const Color(0xFF64F58D),
      );
    }

    return WeeklyComparisonData(
      message: '$percentage% lower mood than selected week',
      color: const Color(0xFFFF6B6B),
    );
  }

  int _emotionScore(String? emotion) {
    switch (emotion?.toLowerCase()) {
      case 'happy':
        return 90;
      case 'excited':
        return 85;
      case 'calm':
        return 75;
      case 'neutral':
        return 50;
      case 'anxious':
        return 40;
      case 'lonely':
        return 35;
      case 'stressed':
        return 30;
      case 'sad':
        return 20;
      case 'fearful':
        return 15;
      case 'angry':
        return 10;
      default:
        return 50;
    }
  }

  String _scoreToMood(int score) {
    if (score >= 70) return 'Happy';
    if (score >= 50) return 'Positive';
    if (score >= 40) return 'Neutral';
    return 'Low';
  }

  String _dayLabel(int weekday) {
    switch (weekday) {
      case DateTime.monday:
        return 'Mon';
      case DateTime.tuesday:
        return 'Tue';
      case DateTime.wednesday:
        return 'Wed';
      case DateTime.thursday:
        return 'Thur';
      case DateTime.friday:
        return 'Fri';
      case DateTime.saturday:
        return 'Sat';
      case DateTime.sunday:
        return 'Sun';
      default:
        return '';
    }
  }
}
