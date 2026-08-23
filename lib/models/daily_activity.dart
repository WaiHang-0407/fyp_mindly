class DailyActivity {
  const DailyActivity({
    this.id,
    required this.title,
    required this.description,
    this.durationMinutes,
    this.videoUrl,
    this.isActive = true,
    this.createdBy,
    this.createdAt,
    this.updatedAt,
    this.moodTags = const [],
  });

  final String? id;
  final String title;
  final String description;
  final int? durationMinutes;
  final String? videoUrl;
  final bool isActive;
  final String? createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final List<String> moodTags;

  factory DailyActivity.fromJson(Map<String, dynamic> json) {
    return DailyActivity(
      id: json['id'] as String?,
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      durationMinutes: json['duration_minutes'] as int?,
      videoUrl: json['video_url'] as String?,
      isActive: json['is_active'] as bool? ?? true,
      createdBy: json['created_by'] as String?,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? ''),
      updatedAt: DateTime.tryParse(json['updated_at'] as String? ?? ''),
      moodTags:
          (json['mood_tags'] as List<dynamic>?)
              ?.map((tag) => tag.toString())
              .toList() ??
          const [],
    );
  }

  Map<String, dynamic> toCreateJson() {
    return {
      'title': title,
      'description': description,
      if (durationMinutes != null) 'duration_minutes': durationMinutes,
      if (videoUrl != null && videoUrl!.isNotEmpty) 'video_url': videoUrl,
      if (createdBy != null) 'created_by': createdBy,
      'mood_tags': moodTags,
    };
  }

  Map<String, dynamic> toUpdateJson() {
    return {
      'title': title,
      'description': description,
      'duration_minutes': durationMinutes,
      'video_url': videoUrl != null && videoUrl!.isNotEmpty ? videoUrl : null,
      'mood_tags': moodTags,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }
}
