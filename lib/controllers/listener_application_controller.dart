// controllers/listener_application_controller.dart

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/listener_application.dart';
import '../models/patient.dart';
import '../repositories/listener_application_repository.dart';
import '../repositories/patient_table_repository.dart';

/// Word count (not character count) -- shared between the live "N / 200
/// words" counter on the application form and the submit-time validation
/// below, so the two can never drift apart.
int wordCount(String? text) {
  if (text == null) return 0;
  final trimmed = text.trim();
  if (trimmed.isEmpty) return 0;
  return trimmed.split(RegExp(r'\s+')).length;
}

const int kListenerApplicationMaxDescriptionWords = 200;

class ListenerApplicationController {
  final ListenerApplicationRepository _repo = ListenerApplicationRepository();
  final PatientRepository _patientRepo = PatientRepository();
  final supabase = Supabase.instance.client;

  String? get currentUserId => supabase.auth.currentUser?.id;

  /// Existing patient profile, used to pre-fill name/DOB/gender.
  Future<PatientModel?> getPrefillProfile() async {
    final userId = currentUserId;
    if (userId == null) return null;
    return await _patientRepo.getPatientById(userId);
  }

  /// The applicant's most recent application (any status), or null if
  /// they've never applied. Drives the status-gate on the application page.
  Future<ListenerApplicationModel?> getMyLatestApplication() async {
    final userId = currentUserId;
    if (userId == null) return null;
    return await _repo.getLatestApplication(userId);
  }

  Future<String?> withdrawApplication(String applicationId) async {
    if (currentUserId == null) return 'User is not logged in.';
    return await _repo.withdrawApplication(applicationId);
  }

  Future<String?> submitApplication({
    required String fullName,
    required DateTime dob,
    required String gender,
    required String currentStatus, // student | working | both | other
    String? institution,
    String? course,
    String? occupation,
    String? industry,
    required bool previousSupportExperience,
    String? previousSupportExperienceDescription,
    required bool personalChallenges,
    String? personalChallengesDescription,
    required bool relevantTraining,
    String? relevantTrainingDescription,
    required bool comfortableWithEmotionalSupport,
    required bool agreesConfidentiality,
    required bool understandsListenerBoundaries,
    File? documentFile,
    String? documentFileName,
  }) async {
    final userId = currentUserId;
    if (userId == null) {
      return 'User is not logged in.';
    }

    if (fullName.trim().isEmpty) {
      return 'Full name is required.';
    }
    if (gender.trim().isEmpty) {
      return 'Gender is required.';
    }

    if ((currentStatus == 'student' || currentStatus == 'both') &&
        (institution == null || institution.trim().isEmpty)) {
      return 'Institution is required.';
    }
    if ((currentStatus == 'working' || currentStatus == 'both') &&
        (occupation == null || occupation.trim().isEmpty)) {
      return 'Occupation is required.';
    }

    if (previousSupportExperience &&
        (previousSupportExperienceDescription == null ||
            previousSupportExperienceDescription.trim().isEmpty)) {
      return 'Please describe your experience, or change your answer to No.';
    }
    if (personalChallenges &&
        (personalChallengesDescription == null ||
            personalChallengesDescription.trim().isEmpty)) {
      return 'Please describe how you handled the situation, or change your answer to No.';
    }
    if (relevantTraining &&
        (relevantTrainingDescription == null ||
            relevantTrainingDescription.trim().isEmpty)) {
      return 'Please describe your training or experience, or change your answer to No.';
    }

    if (wordCount(previousSupportExperienceDescription) >
            kListenerApplicationMaxDescriptionWords ||
        wordCount(personalChallengesDescription) >
            kListenerApplicationMaxDescriptionWords ||
        wordCount(relevantTrainingDescription) >
            kListenerApplicationMaxDescriptionWords) {
      return 'Descriptions must be $kListenerApplicationMaxDescriptionWords words or fewer.';
    }

    if (!comfortableWithEmotionalSupport) {
      return 'A Mindly listener needs to be comfortable listening to others share personal or emotional difficulties.';
    }
    if (!agreesConfidentiality || !understandsListenerBoundaries) {
      return 'Please accept all required declarations to continue.';
    }

    String? documentUrl;
    String? documentName;
    if (documentFile != null && documentFileName != null) {
      final path =
          await _repo.uploadDocument(documentFile, userId, documentFileName);
      if (path == null) {
        return 'Failed to upload document. Please try again or submit without it.';
      }
      documentUrl = path;
      documentName = documentFileName;
    }

    final payload = {
      'user_id': userId,
      'full_name': fullName.trim(),
      'dob': dob.toIso8601String().split('T').first,
      'gender': gender.trim(),
      'current_status': currentStatus,
      if (institution != null && institution.trim().isNotEmpty)
        'institution': institution.trim(),
      if (course != null && course.trim().isNotEmpty) 'course': course.trim(),
      if (occupation != null && occupation.trim().isNotEmpty)
        'occupation': occupation.trim(),
      if (industry != null && industry.trim().isNotEmpty)
        'industry': industry.trim(),
      'previous_support_experience': previousSupportExperience,
      if (previousSupportExperience)
        'previous_support_experience_description':
            previousSupportExperienceDescription?.trim(),
      'personal_challenges': personalChallenges,
      if (personalChallenges)
        'personal_challenges_description':
            personalChallengesDescription?.trim(),
      'relevant_training': relevantTraining,
      if (relevantTraining)
        'relevant_training_description': relevantTrainingDescription?.trim(),
      if (documentUrl != null) 'document_url': documentUrl,
      if (documentName != null) 'document_name': documentName,
      'comfortable_with_emotional_support': comfortableWithEmotionalSupport,
      'agrees_confidentiality': agreesConfidentiality,
      'understands_listener_boundaries': understandsListenerBoundaries,
    };

    try {
      return await _repo.submitApplication(payload);
    } catch (e) {
      debugPrint('Submit listener application error: $e');
      return 'Failed to submit application.';
    }
  }
}
