class ListenerProfile {
  const ListenerProfile({
    required this.id,
    required this.userId,
    required this.status,
    this.name,
    this.bio,
    this.introductionMessage,
    this.rating,
    this.totalSessions = 0,
    this.totalReviews = 0,
    this.profileUrl,
    this.createdAt,
    this.phoneNo,
    this.gender,
    this.avatarUrl,
    this.deactivatedReason,
    this.deactivatedAt,
  });

  final String id;
  final String userId;
  final String status;
  final String? name;
  final String? bio;
  final String? introductionMessage;
  final double? rating;
  final int totalSessions;
  final int totalReviews;
  final String? profileUrl;
  final DateTime? createdAt;
  final String? phoneNo;
  final String? gender;
  final String? avatarUrl;
  final String? deactivatedReason;
  final DateTime? deactivatedAt;

  bool get isAvailable => status == 'available';
  bool get isSuspended => status == 'suspended';

  String get displayName {
    final value = name?.trim();
    return value == null || value.isEmpty ? 'Unnamed listener' : value;
  }

  String get shortId => id.length <= 8 ? id : id.substring(0, 8);

  String? get displayAvatarUrl {
    final photo = profileUrl?.trim();
    if (photo != null && photo.isNotEmpty) return photo;
    final avatar = avatarUrl?.trim();
    if (avatar != null && avatar.isNotEmpty) return avatar;
    return null;
  }

  ListenerProfile copyWithStatus({
    required String status,
    String? deactivatedReason,
    DateTime? deactivatedAt,
  }) {
    return ListenerProfile(
      id: id,
      userId: userId,
      status: status,
      name: name,
      bio: bio,
      introductionMessage: introductionMessage,
      rating: rating,
      totalSessions: totalSessions,
      totalReviews: totalReviews,
      profileUrl: profileUrl,
      createdAt: createdAt,
      phoneNo: phoneNo,
      gender: gender,
      avatarUrl: avatarUrl,
      deactivatedReason: deactivatedReason,
      deactivatedAt: deactivatedAt,
    );
  }

  factory ListenerProfile.fromRows({
    required Map<String, dynamic> listener,
    Map<String, dynamic>? patient,
    ListenerStats? stats,
  }) {
    return ListenerProfile(
      id: listener['id'] as String,
      userId: listener['user_id'] as String? ?? '',
      status: listener['status'] as String? ?? 'unavailable',
      name: listener['name'] as String?,
      bio: listener['bio'] as String?,
      introductionMessage: listener['introduction_message'] as String?,
      rating: stats == null
          ? (listener['rating'] as num?)?.toDouble()
          : stats.averageRating,
      totalSessions:
          stats?.totalSessions ?? listener['total_sessions'] as int? ?? 0,
      totalReviews:
          stats?.totalReviews ?? listener['total_reviews'] as int? ?? 0,
      profileUrl: listener['profile_url'] as String?,
      createdAt: DateTime.tryParse(listener['created_at'] as String? ?? ''),
      phoneNo: patient?['phoneno'] as String?,
      gender: patient?['gender'] as String?,
      avatarUrl: patient?['avatar_url'] as String?,
      deactivatedReason: listener['deactivated_reason'] as String?,
      deactivatedAt: DateTime.tryParse(
        listener['deactivated_at'] as String? ?? '',
      ),
    );
  }
}

/// Session/review counts computed live from `listener_conversation`, used
/// instead of the `listener` table's own counters since nothing keeps those
/// in sync with the actual conversation history.
class ListenerStats {
  int totalSessions = 0;
  int totalReviews = 0;
  int ratingSum = 0;

  double? get averageRating =>
      totalReviews == 0 ? null : ratingSum / totalReviews;
}
