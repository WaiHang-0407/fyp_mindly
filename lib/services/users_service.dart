import '../models/admin_user.dart';
import '../repositories/users_repository.dart';

class UsersService {
  UsersService({UsersRepository? usersRepository})
    : _usersRepository = usersRepository ?? UsersRepository();

  final UsersRepository _usersRepository;

  Future<({List<AdminUser> users, bool isTruncated})> fetchUsers() {
    return _usersRepository.fetchUsers();
  }

  Future<void> updateUserActiveStatus({
    required String userId,
    required bool isActive,
  }) {
    return _usersRepository.updateUserActiveStatus(
      userId: userId,
      isActive: isActive,
    );
  }

  Future<void> updateUserRole({required String userId, required String role}) {
    return _usersRepository.updateUserRole(userId: userId, role: role);
  }

  Future<void> ensureListenerProfile({
    required String userId,
    required String name,
  }) {
    return _usersRepository.ensureListenerProfile(userId: userId, name: name);
  }

  Future<String> createUser({
    required String email,
    required String password,
    required String name,
    required String role,
    String? gender,
    String? phoneNo,
    DateTime? dob,
  }) {
    return _usersRepository.createUser(
      email: email,
      password: password,
      name: name,
      role: role,
      gender: gender,
      phoneNo: phoneNo,
      dob: dob,
    );
  }
}
