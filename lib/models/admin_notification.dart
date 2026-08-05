class AdminNotificationDraft {
  const AdminNotificationDraft({
    required this.userId,
    required this.title,
    required this.body,
    this.type = 'admin_announcement',
  });

  final String userId;
  final String title;
  final String body;
  final String type;

  Map<String, dynamic> toCreateJson() {
    return {'user_id': userId, 'type': type, 'title': title, 'body': body};
  }
}
