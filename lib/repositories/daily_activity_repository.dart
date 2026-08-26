import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/user_daily_activity.dart';
import 'daily_mood_repository.dart';

class DailyActivityRepository {
  static const int _dailyActivityCount = 3;
  static const _activitySelectColumns =
      'id, is_completed, daily_activities(id, title, description, duration_minutes, video_url)';

  final SupabaseClient supabase;
  final Random _random;
  final DailyMoodRepository _dailyMoodRepository;

  DailyActivityRepository({
    SupabaseClient? supabase,
    Random? random,
    DailyMoodRepository? dailyMoodRepository,
  }) : supabase = supabase ?? Supabase.instance.client,
       _random = random ?? Random(),
       _dailyMoodRepository = dailyMoodRepository ?? DailyMoodRepository();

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
        .select('id, mood_tags')
        .eq('is_active', true);

    final pool = List<Map<String, dynamic>>.from(activePool as List);
    if (pool.isEmpty) return [];

    final recentMood = await _dailyMoodRepository.getMostRecentMood(
      patientId: patientId,
    );
    final chosen = _pickActivities(pool: pool, recentMood: recentMood?.mood);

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

  /// Prioritizes activities tagged for the patient's most recent mood, then
  /// fills any remaining slots from the rest of the pool — so a section
  /// that's always shown never goes empty just because little content has
  /// been mood-tagged yet, while still surfacing tailored picks first.
  List<Map<String, dynamic>> _pickActivities({
    required List<Map<String, dynamic>> pool,
    required String? recentMood,
  }) {
    if (recentMood == null) {
      final shuffled = [...pool]..shuffle(_random);
      return shuffled.take(_dailyActivityCount).toList();
    }

    final matched = <Map<String, dynamic>>[];
    final others = <Map<String, dynamic>>[];
    for (final activity in pool) {
      final tags = (activity['mood_tags'] as List<dynamic>? ?? const []).map(
        (tag) => tag.toString(),
      );
      if (tags.contains(recentMood)) {
        matched.add(activity);
      } else {
        others.add(activity);
      }
    }

    matched.shuffle(_random);
    others.shuffle(_random);

    final chosen = matched.take(_dailyActivityCount).toList();
    if (chosen.length < _dailyActivityCount) {
      chosen.addAll(others.take(_dailyActivityCount - chosen.length));
    }
    return chosen;
  }

  String _dateKey(DateTime value) {
    final local = value.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '${local.year}-$month-$day';
  }
}
