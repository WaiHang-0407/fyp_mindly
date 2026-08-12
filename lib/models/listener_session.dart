class ListenerSession {
  const ListenerSession({
    required this.id,
    required this.patientId,
    required this.listenerId,
    required this.status,
    required this.requestStatus,
    this.startedAt,
    this.endedAt,
    this.acceptedAt,
    this.patientRating,
    this.patientRemark,
    this.ratedAt,
    this.patientName,
  });

  final String id;
  final String patientId;
  final String listenerId;
  final String status;
  final String requestStatus;
  final DateTime? startedAt;
  final DateTime? endedAt;
  final DateTime? acceptedAt;
  final int? patientRating;
  final String? patientRemark;
  final DateTime? ratedAt;
  final String? patientName;

  bool get isRated => patientRating != null;

  String get displayPatientName {
    final value = patientName?.trim();
    return value == null || value.isEmpty ? 'Unknown patient' : value;
  }

  factory ListenerSession.fromRow(
    Map<String, dynamic> row, {
    String? patientName,
  }) {
    return ListenerSession(
      id: row['id'] as String,
      patientId: row['patient_id'] as String? ?? '',
      listenerId: row['listener_id'] as String? ?? '',
      status: row['status'] as String? ?? '',
      requestStatus: row['request_status'] as String? ?? '',
      startedAt: DateTime.tryParse(row['started_at'] as String? ?? ''),
      endedAt: DateTime.tryParse(row['ended_at'] as String? ?? ''),
      acceptedAt: DateTime.tryParse(row['accepted_at'] as String? ?? ''),
      patientRating: row['patient_rating'] as int?,
      patientRemark: row['patient_remark'] as String?,
      ratedAt: DateTime.tryParse(row['rated_at'] as String? ?? ''),
      patientName: patientName,
    );
  }
}
