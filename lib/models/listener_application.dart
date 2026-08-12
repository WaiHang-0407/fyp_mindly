class ListenerApplication {
  const ListenerApplication({
    required this.id,
    required this.userId,
    required this.fullName,
    required this.gender,
    required this.currentStatus,
    required this.previousSupportExperience,
    required this.personalChallenges,
    required this.relevantTraining,
    required this.comfortableWithEmotionalSupport,
    required this.agreesConfidentiality,
    required this.understandsListenerBoundaries,
    required this.status,
    this.dob,
    this.institution,
    this.course,
    this.occupation,
    this.industry,
    this.previousSupportExperienceDescription,
    this.personalChallengesDescription,
    this.relevantTrainingDescription,
    this.documentUrl,
    this.documentName,
    this.rejectionReason,
    this.submittedAt,
    this.reviewedAt,
    this.reviewedBy,
    this.createdAt,
    this.updatedAt,
    this.phoneNo,
    this.avatarUrl,
  });

  final String id;
  final String userId;
  final String fullName;
  final String gender;
  final String currentStatus;
  final bool previousSupportExperience;
  final bool personalChallenges;
  final bool relevantTraining;
  final bool comfortableWithEmotionalSupport;
  final bool agreesConfidentiality;
  final bool understandsListenerBoundaries;
  final String status;
  final DateTime? dob;
  final String? institution;
  final String? course;
  final String? occupation;
  final String? industry;
  final String? previousSupportExperienceDescription;
  final String? personalChallengesDescription;
  final String? relevantTrainingDescription;
  final String? documentUrl;
  final String? documentName;
  final String? rejectionReason;
  final DateTime? submittedAt;
  final DateTime? reviewedAt;
  final String? reviewedBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? phoneNo;
  final String? avatarUrl;

  bool get isPending => status == 'pending';
  bool get isApproved => status == 'approved';
  bool get isRejected => status == 'rejected';

  int? get age {
    final birthDate = dob;
    if (birthDate == null) return null;
    final now = DateTime.now();
    var years = now.year - birthDate.year;
    if (now.month < birthDate.month ||
        (now.month == birthDate.month && now.day < birthDate.day)) {
      years -= 1;
    }
    return years;
  }

  factory ListenerApplication.fromRow(
    Map<String, dynamic> row, {
    String? phoneNo,
    String? avatarUrl,
  }) {
    return ListenerApplication(
      id: row['id'] as String,
      userId: row['user_id'] as String? ?? '',
      fullName: row['full_name'] as String? ?? '',
      gender: row['gender'] as String? ?? '',
      currentStatus: row['current_status'] as String? ?? '',
      previousSupportExperience:
          row['previous_support_experience'] as bool? ?? false,
      personalChallenges: row['personal_challenges'] as bool? ?? false,
      relevantTraining: row['relevant_training'] as bool? ?? false,
      comfortableWithEmotionalSupport:
          row['comfortable_with_emotional_support'] as bool? ?? false,
      agreesConfidentiality: row['agrees_confidentiality'] as bool? ?? false,
      understandsListenerBoundaries:
          row['understands_listener_boundaries'] as bool? ?? false,
      status: row['status'] as String? ?? 'pending',
      dob: DateTime.tryParse(row['dob'] as String? ?? ''),
      institution: row['institution'] as String?,
      course: row['course'] as String?,
      occupation: row['occupation'] as String?,
      industry: row['industry'] as String?,
      previousSupportExperienceDescription:
          row['previous_support_experience_description'] as String?,
      personalChallengesDescription:
          row['personal_challenges_description'] as String?,
      relevantTrainingDescription:
          row['relevant_training_description'] as String?,
      documentUrl: row['document_url'] as String?,
      documentName: row['document_name'] as String?,
      rejectionReason: row['rejection_reason'] as String?,
      submittedAt: DateTime.tryParse(row['submitted_at'] as String? ?? ''),
      reviewedAt: DateTime.tryParse(row['reviewed_at'] as String? ?? ''),
      reviewedBy: row['reviewed_by'] as String?,
      createdAt: DateTime.tryParse(row['created_at'] as String? ?? ''),
      updatedAt: DateTime.tryParse(row['updated_at'] as String? ?? ''),
      phoneNo: phoneNo,
      avatarUrl: avatarUrl,
    );
  }
}
