import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/report.dart';

class ReportsTableRepository {
  final SupabaseClient supabase;

  ReportsTableRepository({SupabaseClient? supabase})
    : supabase = supabase ?? Supabase.instance.client;

  Future<void> insertPostReport({
    required String reporterId,
    required String postId,
    required String reason,
  }) async {
    final report = Report(
      reporterId: reporterId,
      postId: postId,
      reason: reason,
    );
    await supabase.from('reports').insert(report.toMap());
  }

  Future<void> insertCommentReport({
    required String reporterId,
    required String commentId,
    required String reason,
  }) async {
    final report = Report(
      reporterId: reporterId,
      commentId: commentId,
      reason: reason,
    );
    await supabase.from('reports').insert(report.toMap());
  }

  Future<void> insertActivityReport({
    required String reporterId,
    required String activityId,
    required String reason,
  }) async {
    final report = Report(
      reporterId: reporterId,
      activityId: activityId,
      reason: reason,
    );
    await supabase.from('reports').insert(report.toMap());
  }

  Future<void> insertActivityPathReport({
    required String reporterId,
    required String activityPathId,
    required String reason,
  }) async {
    final report = Report(
      reporterId: reporterId,
      activityPathId: activityPathId,
      reason: reason,
    );
    await supabase.from('reports').insert(report.toMap());
  }

  Future<void> insertMessageReport({
    required String reporterId,
    required String messageId,
    required String reason,
  }) async {
    final report = Report(
      reporterId: reporterId,
      messageId: messageId,
      reason: reason,
    );
    await supabase.from('reports').insert(report.toMap());
  }

  Future<void> insertUserReport({
    required String reporterId,
    required String reportedUserId,
    required String reason,
  }) async {
    final report = Report(
      reporterId: reporterId,
      reportedUserId: reportedUserId,
      reason: reason,
    );
    await supabase.from('reports').insert(report.toMap());
  }
}
