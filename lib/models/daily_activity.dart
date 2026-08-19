class DailyActivity {
  final String id;
  final String title;
  final String description;
  final int? durationMinutes;
  final String? videoUrl;

  const DailyActivity({
    required this.id,
    required this.title,
    required this.description,
    this.durationMinutes,
    this.videoUrl,
  });

  factory DailyActivity.fromMap(Map<String, dynamic> map) {
    final duration = map['duration_minutes'];
    final videoUrl = map['video_url']?.toString();
    return DailyActivity(
      id: map['id'].toString(),
      title: map['title']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      durationMinutes: duration is int
          ? duration
          : int.tryParse(duration?.toString() ?? ''),
      videoUrl: videoUrl == null || videoUrl.isEmpty ? null : videoUrl,
    );
  }
}
