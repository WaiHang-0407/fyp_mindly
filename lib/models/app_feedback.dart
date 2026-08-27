class AppFeedback {
  const AppFeedback({
    required this.id,
    required this.userId,
    this.role,
    required this.rating,
    this.message,
    this.createdAt,
    this.userName,
  });

  final String id;
  final String userId;
  final String? role;
  final int rating;
  final String? message;
  final DateTime? createdAt;
  final String? userName;

  factory AppFeedback.fromJson(Map<String, dynamic> json, {String? userName}) {
    return AppFeedback(
      id: json['id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      role: json['role'] as String?,
      rating: (json['rating'] as num?)?.toInt() ?? 0,
      message: json['message'] as String?,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? ''),
      userName: userName,
    );
  }
}
