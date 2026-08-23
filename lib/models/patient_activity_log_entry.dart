class PatientActivityLogEntry {
  const PatientActivityLogEntry({
    this.id,
    required this.patientId,
    required this.action,
    this.targetType,
    required this.createdAt,
  });

  final String? id;
  final String patientId;
  final String action;
  final String? targetType;
  final DateTime createdAt;

  String get displayAction {
    switch (action) {
      case 'post_created':
        return 'Created a post';
      case 'post_deleted':
        return 'Deleted a post';
      case 'post_archived':
        return 'Archived a post';
      case 'post_unarchived':
        return 'Restored a post';
      case 'post_saved':
        return 'Saved a post';
      case 'post_unsaved':
        return 'Removed a saved post';
      case 'post_liked':
        return 'Liked a post';
      case 'post_reported':
        return 'Reported a post';
      case 'comment_created':
        return 'Commented on a post';
      case 'comment_replied':
        return 'Replied to a comment';
      case 'comment_deleted':
        return 'Deleted a comment';
      case 'comment_reported':
        return 'Reported a comment';
      case 'activity_registered':
        return 'Registered for an activity';
      case 'activity_cancelled':
        return 'Cancelled an activity registration';
      case 'profile_updated':
        return 'Updated their profile';
      case 'personalization_updated':
        return 'Updated their preferences';
      case 'avatar_updated':
        return 'Changed their profile picture';
      case 'chat_started':
        return 'Started an AI companion chat';
      case 'activity_path_selected':
        return 'Started an activity path';
      default:
        return action.replaceAll('_', ' ');
    }
  }

  factory PatientActivityLogEntry.fromJson(Map<String, dynamic> json) {
    return PatientActivityLogEntry(
      id: json['id'] as String?,
      patientId: json['patient_id'] as String? ?? '',
      action: json['action'] as String? ?? '',
      targetType: json['target_type'] as String?,
      createdAt:
          DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
