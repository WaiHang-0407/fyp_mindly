import 'daily_mood.dart';

class UserMoodSummary {
  const UserMoodSummary({required this.entries, required this.trendDirection});

  /// Ordered by [DailyMood.moodDate] ascending, oldest first.
  final List<DailyMood> entries;
  final String trendDirection;

  DailyMood? get latest => entries.isEmpty ? null : entries.last;

  double get averageScore {
    if (entries.isEmpty) return 0;
    final total = entries.fold<int>(0, (sum, entry) => sum + entry.score);
    return total / entries.length;
  }

  /// Mirrors fyp_latest's WeeklyReportController trend logic: compares the
  /// average score of the first half of the window against the second half,
  /// with a 5-point threshold before calling it a real trend rather than
  /// noise.
  factory UserMoodSummary.fromEntries(List<DailyMood> entries) {
    final sorted = [...entries]
      ..sort((a, b) => a.moodDate.compareTo(b.moodDate));

    if (sorted.length < 2) {
      return UserMoodSummary(
        entries: sorted,
        trendDirection: 'Not enough data',
      );
    }

    final midpoint = sorted.length ~/ 2;
    final firstHalf = sorted.sublist(0, midpoint);
    final secondHalf = sorted.sublist(midpoint);

    final firstAverage =
        firstHalf.fold<int>(0, (sum, entry) => sum + entry.score) /
        firstHalf.length;
    final secondAverage =
        secondHalf.fold<int>(0, (sum, entry) => sum + entry.score) /
        secondHalf.length;

    final difference = secondAverage - firstAverage;
    final trendDirection = difference >= 5
        ? 'Rising'
        : difference <= -5
        ? 'Falling'
        : 'Stable';

    return UserMoodSummary(entries: sorted, trendDirection: trendDirection);
  }
}
