// repositories/listener_application_repository.dart

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/listener_application.dart';

class ListenerApplicationRepository {
  final supabase = Supabase.instance.client;

  static const String _documentsBucket = 'listener-application-documents';

  /// The applicant's most recent application (any status), or null if
  /// they've never applied.
  Future<ListenerApplicationModel?> getLatestApplication(String userId) async {
    try {
      final data = await supabase
          .from('listener_applications')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();

      if (data == null) return null;
      return ListenerApplicationModel.fromMap(data);
    } catch (e) {
      debugPrint('Get latest listener application error: $e');
      return null;
    }
  }

  /// Returns null on success, or a user-facing error message.
  Future<String?> submitApplication(Map<String, dynamic> payload) async {
    try {
      await supabase.from('listener_applications').insert(payload);
      return null;
    } on PostgrestException catch (e) {
      if (e.code == '23505') {
        return 'You already have a pending listener application.';
      }
      debugPrint('Submit listener application error: $e');
      return 'Failed to submit application.';
    } catch (e) {
      debugPrint('Submit listener application error: $e');
      return 'Failed to submit application.';
    }
  }

  /// Returns null on success, or a user-facing error message.
  Future<String?> withdrawApplication(String applicationId) async {
    try {
      final updatedRows = await supabase
          .from('listener_applications')
          .update({
            'status': 'withdrawn',
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', applicationId)
          .eq('status', 'pending')
          .select('id');

      if ((updatedRows as List).isEmpty) {
        return 'This application can no longer be withdrawn.';
      }
      return null;
    } catch (e) {
      debugPrint('Withdraw listener application error: $e');
      return 'Failed to withdraw application.';
    }
  }

  /// Uploads a supporting document to the private documents bucket at
  /// `<userId>/<fileName>` and returns the storage object path (not a
  /// public URL -- the bucket is private). Returns null on failure.
  Future<String?> uploadDocument(
    File file,
    String userId,
    String fileName,
  ) async {
    try {
      final path = '$userId/${DateTime.now().millisecondsSinceEpoch}_$fileName';
      await supabase.storage.from(_documentsBucket).upload(path, file);
      return path;
    } catch (e) {
      debugPrint('Upload listener application document error: $e');
      return null;
    }
  }

  /// Short-lived signed URL for previewing a private document.
  Future<String?> getSignedDocumentUrl(String path) async {
    try {
      return await supabase.storage
          .from(_documentsBucket)
          .createSignedUrl(path, 3600);
    } catch (e) {
      debugPrint('Get signed document URL error: $e');
      return null;
    }
  }
}
