import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PremiumStatusRepository {
  final supabase = Supabase.instance.client;

  Future<Map<String, bool>> findPremiumByIds(List<String> userIds) async {
    if (userIds.isEmpty) return {};

    try {
      final data = await supabase
          .from('premium_status')
          .select('patient_id, is_premium')
          .inFilter('patient_id', userIds.toSet().toList());

      final result = <String, bool>{};
      for (final item in data as List) {
        final id = item['patient_id']?.toString();
        if (id != null) {
          result[id] = item['is_premium'] == true;
        }
      }
      return result;
    } catch (e) {
      debugPrint('Find premium status by ids error: $e');
      return {};
    }
  }
}
