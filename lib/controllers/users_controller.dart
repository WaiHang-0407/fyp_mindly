import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/admin_user.dart';
import '../services/admin_activity_logs_service.dart';
import '../services/users_service.dart';

enum JoinedDateSort { newestFirst, oldestFirst }

class UsersController extends ChangeNotifier {
  UsersController({
    UsersService? usersService,
    AdminActivityLogsService? adminActivityLogsService,
  }) : _usersService = usersService ?? UsersService(),
       _adminActivityLogsService =
           adminActivityLogsService ?? AdminActivityLogsService();

  final UsersService _usersService;
  final AdminActivityLogsService _adminActivityLogsService;

  /// Roles an admin can assign, either when creating a new account or when
  /// switching an existing user's role.
  ///
  /// `patient_listener` is deliberately excluded — that role means "a
  /// patient who applied and was approved to also be a listener," and is
  /// only ever set by the application-approval flow (Listeners tab), which
  /// also creates the matching `listener` row. `listener` is a plain
  /// listener-only account (no patient access) and is fine to assign here;
  /// [updateUserRole] makes sure it gets a `listener` row too.
  static const assignableRoles = ['patient', 'listener', 'admin'];

  bool _isLoading = false;
  bool _isUpdatingStatus = false;
  bool _isUpdatingRole = false;
  bool _isCreatingUser = false;
  bool _isTruncated = false;
  String? _errorMessage;
  List<AdminUser> _users = const [];
  String _searchQuery = '';
  String? _roleFilter;
  String? _genderFilter;
  int? _joinedYearFilter;
  JoinedDateSort _joinedDateSort = JoinedDateSort.newestFirst;

  bool get isLoading => _isLoading;
  bool get isUpdatingStatus => _isUpdatingStatus;
  bool get isUpdatingRole => _isUpdatingRole;
  bool get isCreatingUser => _isCreatingUser;
  bool get isTruncated => _isTruncated;
  String? get errorMessage => _errorMessage;
  List<AdminUser> get users => _users;
  String get searchQuery => _searchQuery;
  String? get roleFilter => _roleFilter;
  String? get genderFilter => _genderFilter;
  int? get joinedYearFilter => _joinedYearFilter;
  JoinedDateSort get joinedDateSort => _joinedDateSort;

  List<String> get roleOptions {
    final roles = {
      for (final user in _users)
        if (user.role.trim().isNotEmpty) user.role,
    }.toList();

    roles.sort();
    return roles;
  }

  List<String> get genderOptions {
    final genders = {
      for (final user in _users)
        if ((user.gender ?? '').trim().isNotEmpty) user.gender!.trim(),
    }.toList();

    genders.sort();
    return genders;
  }

  List<int> get joinedYearOptions {
    final years = {
      for (final user in _users)
        if (user.createdAt != null) user.createdAt!.year,
    }.toList();

    years.sort((a, b) => b.compareTo(a));
    return years;
  }

  List<AdminUser> get filteredUsers {
    final query = _searchQuery.trim().toLowerCase();

    final filtered = _users.where((user) {
      if (_roleFilter != null && user.role != _roleFilter) {
        return false;
      }

      if (_genderFilter != null && user.gender?.trim() != _genderFilter) {
        return false;
      }

      if (_joinedYearFilter != null &&
          user.createdAt?.year != _joinedYearFilter) {
        return false;
      }

      if (query.isEmpty) {
        return true;
      }

      return _searchableTextFor(user).contains(query);
    }).toList();

    filtered.sort((a, b) {
      final comparison = _compareJoinedDate(a.createdAt, b.createdAt);
      return _joinedDateSort == JoinedDateSort.newestFirst
          ? comparison
          : -comparison;
    });

    return filtered;
  }

  bool get hasActiveFilters {
    return _searchQuery.trim().isNotEmpty ||
        _roleFilter != null ||
        _genderFilter != null ||
        _joinedYearFilter != null;
  }

  void updateSearchQuery(String value) {
    _searchQuery = value;
    notifyListeners();
  }

  void updateRoleFilter(String? value) {
    _roleFilter = value;
    notifyListeners();
  }

  void updateGenderFilter(String? value) {
    _genderFilter = value;
    notifyListeners();
  }

  void updateJoinedYearFilter(int? value) {
    _joinedYearFilter = value;
    notifyListeners();
  }

  void updateJoinedDateSort(JoinedDateSort value) {
    _joinedDateSort = value;
    notifyListeners();
  }

  void clearFilters() {
    _searchQuery = '';
    _roleFilter = null;
    _genderFilter = null;
    _joinedYearFilter = null;
    notifyListeners();
  }

  int _compareJoinedDate(DateTime? a, DateTime? b) {
    if (a == null && b == null) {
      return 0;
    }
    if (a == null) {
      return 1;
    }
    if (b == null) {
      return -1;
    }

    return b.compareTo(a);
  }

  Future<void> loadUsers() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _usersService.fetchUsers();
      _users = result.users;
      _isTruncated = result.isTruncated;
    } on PostgrestException catch (error) {
      _errorMessage = 'Unable to load users: ${error.message}';
    } catch (error) {
      _errorMessage = 'Unable to load users: $error';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> updateUserActiveStatus({
    required AdminUser user,
    required bool isActive,
  }) async {
    _isUpdatingStatus = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _usersService.updateUserActiveStatus(
        userId: user.id,
        isActive: isActive,
      );
      await _adminActivityLogsService.log(
        action: isActive ? 'user_activated' : 'user_deactivated',
        targetType: 'user',
        targetId: user.id,
      );
      await loadUsers();
    } on PostgrestException catch (error) {
      _errorMessage = 'Unable to update user status: ${error.message}';
    } catch (error) {
      _errorMessage = 'Unable to update user status: $error';
    } finally {
      _isUpdatingStatus = false;
      notifyListeners();
    }
  }

  Future<void> updateUserRole({
    required AdminUser user,
    required String role,
  }) async {
    _isUpdatingRole = true;
    _errorMessage = null;
    notifyListeners();

    try {
      if (role == 'listener') {
        await _usersService.ensureListenerProfile(
          userId: user.id,
          name: user.displayName,
        );
      }
      await _usersService.updateUserRole(userId: user.id, role: role);
      await _adminActivityLogsService.log(
        action: 'user_role_changed_to_$role',
        targetType: 'user',
        targetId: user.id,
      );
      await loadUsers();
    } on PostgrestException catch (error) {
      _errorMessage = 'Unable to update user role: ${error.message}';
    } catch (error) {
      _errorMessage = 'Unable to update user role: $error';
    } finally {
      _isUpdatingRole = false;
      notifyListeners();
    }
  }

  /// Returns null on success, or an error message to show the caller.
  Future<String?> createUser({
    required String email,
    required String password,
    required String name,
    required String role,
    String? gender,
    String? phoneNo,
    DateTime? dob,
  }) async {
    _isCreatingUser = true;
    _errorMessage = null;
    notifyListeners();

    String? failureMessage;
    try {
      final newUserId = await _usersService.createUser(
        email: email,
        password: password,
        name: name,
        role: role,
        gender: gender,
        phoneNo: phoneNo,
        dob: dob,
      );
      await _adminActivityLogsService.log(
        action: 'user_created',
        targetType: 'user',
        targetId: newUserId,
      );
      await loadUsers();
    } on FunctionException catch (error) {
      final details = error.details;
      failureMessage = details is Map && details['error'] is String
          ? details['error'] as String
          : 'Unable to create user (${error.status}).';
    } on PostgrestException catch (error) {
      failureMessage = 'Unable to create user: ${error.message}';
    } catch (error) {
      failureMessage = 'Unable to create user: $error';
    } finally {
      _isCreatingUser = false;
      notifyListeners();
    }

    return failureMessage;
  }

  String _searchableTextFor(AdminUser user) {
    return [
      user.displayName,
      user.id,
      user.shortId,
      user.role,
      user.isActive ? 'active' : 'deactivated',
      user.isSubscribed ? 'subscribed active subscription' : 'not subscribed',
      user.gender ?? '',
      _formatDate(user.createdAt),
      _formatDate(user.subscriptionExpiresAt),
      user.createdAt?.year.toString() ?? '',
    ].join(' ').toLowerCase();
  }

  String _formatDate(DateTime? value) {
    if (value == null) {
      return '';
    }

    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');
    return '$day/$month/${value.year}';
  }
}
