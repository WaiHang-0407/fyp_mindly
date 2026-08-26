import 'package:supabase_flutter/supabase_flutter.dart';

class FeedbackRepository {
  final SupabaseClient supabase;

  FeedbackRepository({SupabaseClient? supabase})
    : supabase = supabase ?? Supabase.instance.client;

  Future<void> submitFeedback({
    required int rating,
    String? message,
    String? role,
  }) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return;

    await supabase.from('app_feedback').insert({
      'user_id': userId,
      'role': role,
      'rating': rating,
      if (message != null && message.isNotEmpty) 'message': message,
    });
  }
}
