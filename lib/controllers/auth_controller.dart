// controllers/auth_controller.dart
import 'dart:async';
import 'package:flutter/material.dart';
import '../repositories/patient_table_repository.dart';
import '../repositories/users_table_repository.dart';
import '../services/auth_service.dart';
import '../presentation/screens/login.dart';
import '../presentation/screens/home_patient.dart';
import '../presentation/screens/profile_query.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../main.dart';

class EmailAuthResult {
  final bool success;
  final String? message;

  const EmailAuthResult({required this.success, this.message});
}

class AuthController {
  final AuthService _authService = AuthService();
  final UsersTableRepository _usersTable = UsersTableRepository();
  final PatientRepository _patientRepo = PatientRepository();
  final supabase = Supabase.instance.client;

  StreamSubscription? _authSubscription;

  void listenToAuthChanges() {
    _authSubscription = supabase.auth.onAuthStateChange.listen((data) async {
      try {
        final AuthChangeEvent event = data.event;
        final Session? session = data.session;

        debugPrint("=== Auth event: $event ===");
        if (event != AuthChangeEvent.signedIn) return;
        if (session == null) {
          debugPrint("Session is null, skipping");
          return;
        }

        final user = session.user;
        debugPrint("Signed in UID: ${user.id}");
        debugPrint("Access token present: ${session.accessToken.isNotEmpty}");

        // Step 1: insert into users
        final userInsertError = await _insertUserIfNotExists(user.id);
        if (userInsertError != null) {
          debugPrint("USERS INSERT FAILED: $userInsertError");
          return; // stop here, patients has FK dependency
        }

        final isActive = await _usersTable.isUserActive(user.id);
        if (!isActive) {
          debugPrint("User is deactivated: ${user.id}");
          await _rejectLogin(
            'Your account has been deactivated. Please contact support.',
          );
          return;
        }

        // Step 2: insert into patients
        final patientInsertError = await _patientRepo.insertPatientIfNotExists(
          user.id,
        );
        if (patientInsertError != null) {
          debugPrint("PATIENTS INSERT FAILED: $patientInsertError");
        }

        // Step 3: check name and route
        final isEmpty = await _patientRepo.isNameEmpty(user.id);
        debugPrint("Is name empty: $isEmpty");

        await cancelAuthListener();

        navigatorKey.currentState?.pushReplacement(
          MaterialPageRoute(
            builder: (_) =>
                isEmpty ? const NameQuery() : const HomePatientPage(),
          ),
        );
      } catch (e, stack) {
        debugPrint("Auth listener error: $e");
        debugPrint("$stack");
        await _rejectLogin(
          'Unable to verify your account status. Please try again later.',
        );
      }
    }, onError: (e) => debugPrint("Auth stream error: $e"));
  }

  Future<void> cancelAuthListener() async {
    await _authSubscription?.cancel();
    _authSubscription = null;
  }

  Future<void> loginWithGoogle() async => await _authService.signInWithGoogle();
  Future<void> loginWithFacebook() async =>
      await _authService.signInWithFacebook();

  Future<EmailAuthResult> loginWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      await _authService.signInWithEmail(email: email, password: password);
      return const EmailAuthResult(success: true);
    } on AuthException catch (e) {
      return EmailAuthResult(success: false, message: e.message);
    } catch (_) {
      return const EmailAuthResult(
        success: false,
        message: 'Unable to log in. Please try again.',
      );
    }
  }

  Future<EmailAuthResult> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _authService.signUpWithEmail(
        email: email,
        password: password,
      );
      if (response.session == null) {
        return const EmailAuthResult(
          success: true,
          message:
              'Check your email to confirm your account, then log in.',
        );
      }
      return const EmailAuthResult(success: true);
    } on AuthException catch (e) {
      return EmailAuthResult(success: false, message: e.message);
    } catch (_) {
      return const EmailAuthResult(
        success: false,
        message: 'Unable to create your account. Please try again.',
      );
    }
  }

  Future<void> _rejectLogin(String message) async {
    await _authService.signOut();
    await cancelAuthListener();
    navigatorKey.currentState?.pushReplacement(
      MaterialPageRoute(
        builder: (_) => LoginPage(message: message),
      ),
    );
  }

  Future<String?> _insertUserIfNotExists(String id) async {
    try {
      final existing = await _usersTable.findById(id);

      if (existing != null) {
        debugPrint("User already exists: $id");
        return null;
      }

      await _usersTable.insertPatientUser(id);
      debugPrint("User inserted: $id");
      return null;
    } catch (e) {
      return e.toString();
    }
  }
}
