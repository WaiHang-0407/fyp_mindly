class DailyActivity {
  final String id;
  final String title;
  final String description;
  final int? durationMinutes;

  const DailyActivity({
    required this.id,
    required this.title,
    required this.description,
    this.durationMinutes,
  });

  factory DailyActivity.fromMap(Map<String, dynamic> map) {
    final duration = map['duration_minutes'];
    return DailyActivity(
      id: map['id'].toString(),
      title: map['title']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      durationMinutes: duration is int
          ? duration
          : int.tryParse(duration?.toString() ?? ''),
    );
  }
}
