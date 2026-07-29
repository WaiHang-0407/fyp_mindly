import 'package:supabase_flutter/supabase_flutter.dart';

class DeviceTokenRepository {
  final SupabaseClient supabase;

  DeviceTokenRepository({SupabaseClient? supabase})
    : supabase = supabase ?? Supabase.instance.client;

  Future<void> upsertToken({
    required String userId,
    required String token,
    required String platform,
  }) async {
    await supabase.from('device_tokens').upsert({
      'user_id': userId,
      'token': token,
      'platform': platform,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'token');
  }

  Future<void> deleteToken(String token) async {
    await supabase.from('device_tokens').delete().eq('token', token);
  }
}
