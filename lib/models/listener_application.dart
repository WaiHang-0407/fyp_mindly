// models/listener_application.dart

class ListenerApplicationModel {
  final String id;
  final String userId;
  final String fullName;
  final DateTime dob;
  final String gender;
  final String currentStatus; // student | working | both | other
  final String? institution;
  final String? course;
  final String? occupation;
  final String? industry;
  final bool previousSupportExperience;
  final String? previousSupportExperienceDescription;
  final bool personalChallenges;
  final String? personalChallengesDescription;
  final bool relevantTraining;
  final String? relevantTrainingDescription;
  final String? documentUrl; // storage object path (bucket is private), not a public URL
  final String? documentName;
  final bool comfortableWithEmotionalSupport;
  final bool agreesConfidentiality;
  final bool understandsListenerBoundaries;
  final String status; // pending | approved | rejected | withdrawn
  final String? rejectionReason;
  final DateTime? submittedAt;
  final DateTime? reviewedAt;
  final String? reviewedBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  ListenerApplicationModel({
    required this.id,
    required this.userId,
    required this.fullName,
    required this.dob,
    required this.gender,
    required this.currentStatus,
    this.institution,
    this.course,
    this.occupation,
    this.industry,
    required this.previousSupportExperience,
    this.previousSupportExperienceDescription,
    required this.personalChallenges,
    this.personalChallengesDescription,
    required this.relevantTraining,
    this.relevantTrainingDescription,
    this.documentUrl,
    this.documentName,
    required this.comfortableWithEmotionalSupport,
    required this.agreesConfidentiality,
    required this.understandsListenerBoundaries,
    required this.status,
    this.rejectionReason,
    this.submittedAt,
    this.reviewedAt,
    this.reviewedBy,
    this.createdAt,
    this.updatedAt,
  });

  factory ListenerApplicationModel.fromMap(Map<String, dynamic> map) {
    return ListenerApplicationModel(
      id: map['id'],
      userId: map['user_id'],
      fullName: map['full_name'],
      dob: DateTime.parse(map['dob']),
      gender: map['gender'],
      currentStatus: map['current_status'],
      institution: map['institution'],
      course: map['course'],
      occupation: map['occupation'],
      industry: map['industry'],
      previousSupportExperience: map['previous_support_experience'] ?? false,
      previousSupportExperienceDescription:
          map['previous_support_experience_description'],
      personalChallenges: map['personal_challenges'] ?? false,
      personalChallengesDescription: map['personal_challenges_description'],
      relevantTraining: map['relevant_training'] ?? false,
      relevantTrainingDescription: map['relevant_training_description'],
      documentUrl: map['document_url'],
      documentName: map['document_name'],
      comfortableWithEmotionalSupport:
          map['comfortable_with_emotional_support'] ?? false,
      agreesConfidentiality: map['agrees_confidentiality'] ?? false,
      understandsListenerBoundaries:
          map['understands_listener_boundaries'] ?? false,
      status: map['status'] ?? 'pending',
      rejectionReason: map['rejection_reason'],
      submittedAt: map['submitted_at'] != null
          ? DateTime.parse(map['submitted_at'])
          : null,
      reviewedAt: map['reviewed_at'] != null
          ? DateTime.parse(map['reviewed_at'])
          : null,
      reviewedBy: map['reviewed_by'],
      createdAt:
          map['created_at'] != null ? DateTime.parse(map['created_at']) : null,
      updatedAt:
          map['updated_at'] != null ? DateTime.parse(map['updated_at']) : null,
    );
  }

  /// Payload for creating a new application. Deliberately omits id/status/
  /// reviewed_*/timestamps -- those are DB-defaulted or admin-only.
  Map<String, dynamic> toInsertMap() {
    return {
      'user_id': userId,
      'full_name': fullName,
      'dob': dob.toIso8601String().split('T').first,
      'gender': gender,
      'current_status': currentStatus,
      if (institution != null) 'institution': institution,
      if (course != null) 'course': course,
      if (occupation != null) 'occupation': occupation,
      if (industry != null) 'industry': industry,
      'previous_support_experience': previousSupportExperience,
      if (previousSupportExperienceDescription != null)
        'previous_support_experience_description':
            previousSupportExperienceDescription,
      'personal_challenges': personalChallenges,
      if (personalChallengesDescription != null)
        'personal_challenges_description': personalChallengesDescription,
      'relevant_training': relevantTraining,
      if (relevantTrainingDescription != null)
        'relevant_training_description': relevantTrainingDescription,
      if (documentUrl != null) 'document_url': documentUrl,
      if (documentName != null) 'document_name': documentName,
      'comfortable_with_emotional_support': comfortableWithEmotionalSupport,
      'agrees_confidentiality': agreesConfidentiality,
      'understands_listener_boundaries': understandsListenerBoundaries,
    };
  }
}
