import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/daily_mood.dart';

class DailyMoodRepository {
  final SupabaseClient supabase;

  DailyMoodRepository({SupabaseClient? supabase})
    : supabase = supabase ?? Supabase.instance.client;

  Future<DailyMood?> getMoodForDate({
    required String patientId,
    required DateTime date,
  }) async {
    try {
      final data = await supabase
          .from('daily_moods')
          .select()
          .eq('patient_id', patientId)
          .eq('mood_date', _dateKey(date))
          .maybeSingle();

      if (data == null) return null;
      return DailyMood.fromMap(Map<String, dynamic>.from(data));
    } catch (e) {
      debugPrint('Get daily mood error: $e');
      return null;
    }
  }

  /// Most recent check-in within the trailing window — the signal used to
  /// tailor daily activity / community activity suggestions to how the
  /// patient has actually been feeling lately.
  Future<DailyMood?> getMostRecentMood({
    required String patientId,
    int withinDays = 7,
  }) async {
    final now = DateTime.now();
    final moods = await getMoodsBetween(
      patientId: patientId,
      startDate: now.subtract(Duration(days: withinDays)),
      endDate: now,
    );
    return moods.isEmpty ? null : moods.last;
  }

  Future<void> upsertMood(DailyMood dailyMood) async {
    await supabase
        .from('daily_moods')
        .upsert(dailyMood.toUpsertMap(), onConflict: 'patient_id,mood_date');
  }

  Future<List<DailyMood>> getMoodsBetween({
    required String patientId,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    try {
      final data = await supabase
          .from('daily_moods')
          .select()
          .eq('patient_id', patientId)
          .gte('mood_date', _dateKey(startDate))
          .lte('mood_date', _dateKey(endDate))
          .order('mood_date', ascending: true);

      return (data as List)
          .map((row) => DailyMood.fromMap(Map<String, dynamic>.from(row)))
          .toList();
    } catch (e) {
      debugPrint('Get daily moods range error: $e');
      return [];
    }
  }

  String _dateKey(DateTime value) {
    final local = value.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '${local.year}-$month-$day';
  }
}
