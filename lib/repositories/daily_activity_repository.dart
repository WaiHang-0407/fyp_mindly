import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/user_daily_activity.dart';

class DailyActivityRepository {
  static const int _dailyActivityCount = 3;
  static const _activitySelectColumns =
      'id, is_completed, daily_activities(id, title, description, duration_minutes, video_url)';

  final SupabaseClient supabase;
  final Random _random;

  DailyActivityRepository({SupabaseClient? supabase, Random? random})
    : supabase = supabase ?? Supabase.instance.client,
      _random = random ?? Random();

  Future<List<UserDailyActivity>> getTodaysActivities({
    required String patientId,
    required DateTime date,
  }) async {
    final dateKey = _dateKey(date);

    try {
      final existing = await supabase
          .from('user_daily_activities')
          .select(_activitySelectColumns)
          .eq('patient_id', patientId)
          .eq('activity_date', dateKey)
          .order('created_at', ascending: true);

      final rows = List<Map<String, dynamic>>.from(existing as List);
      if (rows.isNotEmpty) {
        return rows.map(UserDailyActivity.fromMap).toList();
      }

      return await _assignNewActivities(patientId: patientId, dateKey: dateKey);
    } catch (e) {
      debugPrint('Get daily activities error: $e');
      return [];
    }
  }

  Future<void> setCompleted({
    required String id,
    required bool isCompleted,
  }) async {
    await supabase
        .from('user_daily_activities')
        .update({
          'is_completed': isCompleted,
          'completed_at': isCompleted
              ? DateTime.now().toUtc().toIso8601String()
              : null,
        })
        .eq('id', id);
  }

  Future<List<UserDailyActivity>> _assignNewActivities({
    required String patientId,
    required String dateKey,
  }) async {
    final activePool = await supabase
        .from('daily_activities')
        .select('id')
        .eq('is_active', true);

    final pool = List<Map<String, dynamic>>.from(activePool as List);
    if (pool.isEmpty) return [];

    pool.shuffle(_random);
    final chosen = pool.take(_dailyActivityCount);

    final inserted = await supabase
        .from('user_daily_activities')
        .upsert([
          for (final activity in chosen)
            {
              'patient_id': patientId,
              'activity_id': activity['id'],
              'activity_date': dateKey,
            },
        ], onConflict: 'patient_id,activity_id,activity_date')
        .select(_activitySelectColumns);

    final rows = List<Map<String, dynamic>>.from(inserted as List);
    return rows.map(UserDailyActivity.fromMap).toList();
  }

  String _dateKey(DateTime value) {
    final local = value.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '${local.year}-$month-$day';
  }
}
