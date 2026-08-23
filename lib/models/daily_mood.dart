class DailyMood {
  const DailyMood({
    this.id,
    required this.patientId,
    required this.mood,
    required this.moodDate,
    this.createdAt,
  });

  final String? id;
  final String patientId;
  final String mood;
  final DateTime moodDate;
  final DateTime? createdAt;

  /// Mirrors fyp_latest's WeeklyReportController._dailyMoodScore mapping,
  /// so admin-side trend scoring matches what patients see in their own
  /// weekly report.
  int get score {
    switch (mood) {
      case 'Happy':
        return 90;
      case 'Energetic':
        return 85;
      case 'Calm':
        return 75;
      case 'Fine':
        return 55;
      case 'Low':
        return 25;
      default:
        return 50;
    }
  }

  factory DailyMood.fromJson(Map<String, dynamic> json) {
    return DailyMood(
      id: json['id'] as String?,
      patientId: json['patient_id'] as String? ?? '',
      mood: json['mood'] as String? ?? '',
      moodDate: DateTime.parse(json['mood_date'] as String),
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? ''),
    );
  }
}
