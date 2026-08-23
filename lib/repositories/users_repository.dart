import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/database_tables.dart';
import '../models/admin_user.dart';

class UsersRepository {
  UsersRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  /// Users currently fetches everything into memory to power full
  /// client-side search/filter/sort across every field — this cap prevents
  /// unbounded growth as the user base scales, while [isTruncated] tells the
  /// UI when a search is no longer looking at the complete data set.
  static const maxUsers = 2000;

  Future<({List<AdminUser> users, bool isTruncated})> fetchUsers() async {
    final users = await _client
        .from(DatabaseTables.users)
        .select('id, role, is_active, created_at')
        .order('created_at', ascending: false)
        .limit(maxUsers + 1);

    final allRows = users.cast<Map<String, dynamic>>();
    final isTruncated = allRows.length > maxUsers;
    final userRows = isTruncated ? allRows.sublist(0, maxUsers) : allRows;

    if (userRows.isEmpty) {
      return (users: const <AdminUser>[], isTruncated: false);
    }

    final userIds = userRows.map((row) => row['id'] as String).toList();
    final patients = await _client
        .from(DatabaseTables.patients)
        .select(
          'id, name, gender, phoneno, avatar_url, dob, condition, '
          'fav_animal, fav_activity',
        )
        .inFilter('id', userIds);

    final patientRows = patients.cast<Map<String, dynamic>>();
    final patientsById = {
      for (final patient in patientRows) patient['id'] as String: patient,
    };

    final subscriptions = await _client
        .from(DatabaseTables.subscriptions)
        .select('patient_id, is_active, expires_at')
        .inFilter('patient_id', userIds);

    final subscriptionRows = subscriptions.cast<Map<String, dynamic>>();
    final subscriptionsByPatientId = {
      for (final subscription in subscriptionRows)
        subscription['patient_id'] as String: subscription,
    };

    return (
      users: [
        for (final user in userRows)
          AdminUser.fromRows(
            user: user,
            patient: patientsById[user['id'] as String],
            subscription: subscriptionsByPatientId[user['id'] as String],
          ),
      ],
      isTruncated: isTruncated,
    );
  }

  Future<void> updateUserActiveStatus({
    required String userId,
    required bool isActive,
  }) {
    return _client
        .from(DatabaseTables.users)
        .update({'is_active': isActive})
        .eq('id', userId);
  }

  Future<void> updateUserRole({required String userId, required String role}) {
    return _client
        .from(DatabaseTables.users)
        .update({'role': role})
        .eq('id', userId);
  }

  /// Account creation needs `auth.admin.createUser`, which requires the
  /// service role key — that can never live in this client, so it's done by
  /// an Edge Function instead. Throws [FunctionException] on failure.
  Future<String> createUser({
    required String email,
    required String password,
    required String name,
    required String role,
    String? gender,
    String? phoneNo,
    DateTime? dob,
  }) async {
    final response = await _client.functions.invoke(
      'admin-create-user',
      body: {
        'email': email,
        'password': password,
        'name': name,
        'role': role,
        if (gender != null) 'gender': gender,
        if (phoneNo != null) 'phoneNo': phoneNo,
        if (dob != null) 'dob': dob.toIso8601String().substring(0, 10),
      },
    );

    final data = response.data;
    if (data is! Map || data['id'] is! String) {
      throw const FormatException('Unexpected response from server.');
    }

    return data['id'] as String;
  }
}
