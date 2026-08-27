import 'package:flutter/material.dart';

import '../../controllers/users_controller.dart';
import '../../models/admin_user.dart';
import '../widgets/detail_view.dart';
import 'user_details.dart';

class UsersPage extends StatefulWidget {
  UsersPage({super.key, UsersController? usersController})
    : usersController = usersController ?? _DefaultUsersController();

  final UsersController usersController;

  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.usersController.addListener(_handleControllerChanged);
    widget.usersController.loadUsers();
  }

  @override
  void dispose() {
    widget.usersController.removeListener(_handleControllerChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _handleControllerChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.usersController;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _UsersHeader(
              totalUsers: controller.users.length,
              visibleUsers: controller.filteredUsers.length,
              isLoading: controller.isLoading,
              onRefresh: controller.loadUsers,
              onAddUser: () => _showAddUserDialog(context, controller),
            ),
            if (controller.isTruncated) ...[
              const SizedBox(height: 10),
              _TruncationBanner(shownCount: controller.users.length),
            ],
            const SizedBox(height: 18),
            _UsersFilters(
              controller: controller,
              searchController: _searchController,
            ),
            const SizedBox(height: 22),
            Expanded(
              child: Card(
                elevation: 0,
                color: Colors.white,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(Radius.circular(8)),
                ),
                child: _UsersBody(controller: controller),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DefaultUsersController extends UsersController {
  _DefaultUsersController();
}

class _TruncationBanner extends StatelessWidget {
  const _TruncationBanner({required this.shownCount});

  final int shownCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3CD),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, size: 18, color: Color(0xFF8A5A00)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Showing the most recently joined $shownCount accounts. '
              'Search and filters only apply within this set — narrow your '
              'search to be sure you\'re not missing an older account.',
              style: const TextStyle(
                color: Color(0xFF8A5A00),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UsersHeader extends StatelessWidget {
  const _UsersHeader({
    required this.totalUsers,
    required this.visibleUsers,
    required this.isLoading,
    required this.onRefresh,
    required this.onAddUser,
  });

  final int totalUsers;
  final int visibleUsers;
  final bool isLoading;
  final VoidCallback onRefresh;
  final VoidCallback onAddUser;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Users',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF17201D),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '$visibleUsers of $totalUsers accounts shown',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFF66736F), fontSize: 15),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        FilledButton.icon(
          onPressed: onAddUser,
          icon: const Icon(Icons.person_add_alt_1_outlined),
          label: const Text('Add User'),
        ),
        const SizedBox(width: 12),
        IconButton.filled(
          onPressed: isLoading ? null : onRefresh,
          tooltip: 'Refresh users',
          icon: const Icon(Icons.refresh),
        ),
      ],
    );
  }
}

Future<void> _showAddUserDialog(
  BuildContext context,
  UsersController controller,
) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return _AddUserDialog(controller: controller);
    },
  );
}

class _AddUserDialog extends StatefulWidget {
  const _AddUserDialog({required this.controller});

  final UsersController controller;

  @override
  State<_AddUserDialog> createState() => _AddUserDialogState();
}

class _AddUserDialogState extends State<_AddUserDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneController = TextEditingController();
  final _genderController = TextEditingController();
  DateTime? _dob;
  String _role = UsersController.assignableRoles.first;
  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String? _submitError;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    _genderController.dispose();
    super.dispose();
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(now.year - 25),
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (picked != null) {
      setState(() => _dob = picked);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _submitError = null;
      _isSubmitting = true;
    });

    final error = await widget.controller.createUser(
      email: _emailController.text.trim(),
      password: _passwordController.text,
      name: _nameController.text.trim(),
      role: _role,
      gender: _genderController.text.trim().isEmpty
          ? null
          : _genderController.text.trim(),
      phoneNo: _phoneController.text.trim().isEmpty
          ? null
          : _phoneController.text.trim(),
      dob: _dob,
    );

    if (!mounted) return;

    if (error == null) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _submitError = error;
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSubmitting = _isSubmitting;

    return DetailDialogShell(
      maxWidth: 560,
      maxHeight: 680,
      actions: [
        TextButton(
          onPressed: isSubmitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: isSubmitting ? null : _submit,
          icon: isSubmitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.check),
          label: Text(isSubmitting ? 'Creating...' : 'Create User'),
        ),
      ],
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Add User',
              style: TextStyle(
                color: Color(0xFF17201D),
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Creates a real account the person can sign in with using the '
              'email and password below.',
              style: TextStyle(color: Color(0xFF66736F), fontSize: 12),
            ),
            const SizedBox(height: 20),
            if (_submitError != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFECEC),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _submitError!,
                  style: const TextStyle(
                    color: Color(0xFFB3261E),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Full name *'),
              validator: (value) => (value == null || value.trim().isEmpty)
                  ? 'Name is required.'
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email *'),
              validator: (value) {
                final trimmed = value?.trim() ?? '';
                if (trimmed.isEmpty) return 'Email is required.';
                if (!trimmed.contains('@') || !trimmed.contains('.')) {
                  return 'Enter a valid email address.';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              decoration: InputDecoration(
                labelText: 'Temporary password *',
                helperText: 'At least 8 characters.',
                suffixIcon: IconButton(
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
              validator: (value) => (value == null || value.length < 8)
                  ? 'Password must be at least 8 characters.'
                  : null,
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _role,
              decoration: const InputDecoration(labelText: 'Role *'),
              items: [
                for (final role in UsersController.assignableRoles)
                  DropdownMenuItem(value: role, child: Text(role)),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _role = value);
              },
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _genderController,
                    decoration: const InputDecoration(labelText: 'Gender'),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Phone'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            InkWell(
              onTap: _pickDob,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Date of birth',
                  suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                ),
                child: Text(
                  _dob == null
                      ? 'Not set'
                      : '${_dob!.day.toString().padLeft(2, '0')}/'
                            '${_dob!.month.toString().padLeft(2, '0')}/'
                            '${_dob!.year}',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UsersFilters extends StatelessWidget {
  const _UsersFilters({
    required this.controller,
    required this.searchController,
  });

  final UsersController controller;
  final TextEditingController searchController;

  @override
  Widget build(BuildContext context) {
    if (searchController.text != controller.searchQuery) {
      searchController.value = TextEditingValue(
        text: controller.searchQuery,
        selection: TextSelection.collapsed(
          offset: controller.searchQuery.length,
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          flex: 3,
          child: TextField(
            controller: searchController,
            onChanged: controller.updateSearchQuery,
            decoration: InputDecoration(
              hintText:
                  'Search name, ID, status, role, gender, subscription, or date',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: controller.searchQuery.trim().isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        searchController.clear();
                        controller.updateSearchQuery('');
                      },
                      icon: const Icon(Icons.close),
                    ),
              filled: true,
              fillColor: Colors.white,
              border: const OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(8)),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        _FilterDropdown<String>(
          width: 150,
          value: controller.roleFilter,
          hint: 'Role',
          items: controller.roleOptions,
          labelFor: (value) => value,
          onChanged: controller.updateRoleFilter,
        ),
        const SizedBox(width: 12),
        _FilterDropdown<String>(
          width: 150,
          value: controller.genderFilter,
          hint: 'Gender',
          items: controller.genderOptions,
          labelFor: (value) => value,
          onChanged: controller.updateGenderFilter,
        ),
        const SizedBox(width: 12),
        _FilterDropdown<int>(
          width: 150,
          value: controller.joinedYearFilter,
          hint: 'Joined',
          items: controller.joinedYearOptions,
          labelFor: (value) => value.toString(),
          onChanged: controller.updateJoinedYearFilter,
        ),
        const SizedBox(width: 12),
        _SortDropdown(
          value: controller.joinedDateSort,
          onChanged: controller.updateJoinedDateSort,
        ),
        const SizedBox(width: 12),
        IconButton.filledTonal(
          onPressed: controller.hasActiveFilters
              ? controller.clearFilters
              : null,
          tooltip: 'Clear filters',
          icon: const Icon(Icons.filter_alt_off_outlined),
        ),
      ],
    );
  }
}

class _SortDropdown extends StatelessWidget {
  const _SortDropdown({required this.value, required this.onChanged});

  final JoinedDateSort value;
  final ValueChanged<JoinedDateSort> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 170,
      child: DropdownButtonFormField<JoinedDateSort>(
        initialValue: value,
        isExpanded: true,
        decoration: const InputDecoration(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(8)),
            borderSide: BorderSide.none,
          ),
          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          prefixIcon: Icon(Icons.sort),
        ),
        items: const [
          DropdownMenuItem(
            value: JoinedDateSort.newestFirst,
            child: Text('Newest first'),
          ),
          DropdownMenuItem(
            value: JoinedDateSort.oldestFirst,
            child: Text('Oldest first'),
          ),
        ],
        onChanged: (value) {
          if (value != null) {
            onChanged(value);
          }
        },
      ),
    );
  }
}

class _FilterDropdown<T> extends StatelessWidget {
  const _FilterDropdown({
    required this.width,
    required this.value,
    required this.hint,
    required this.items,
    required this.labelFor,
    required this.onChanged,
  });

  final double width;
  final T? value;
  final String hint;
  final List<T> items;
  final String Function(T value) labelFor;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: DropdownButtonFormField<T?>(
        initialValue: value,
        isExpanded: true,
        decoration: const InputDecoration(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(8)),
            borderSide: BorderSide.none,
          ),
          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        ),
        hint: Text(hint),
        items: [
          DropdownMenuItem<T?>(value: null, child: Text('All $hint')),
          for (final item in items)
            DropdownMenuItem<T?>(
              value: item,
              child: Text(labelFor(item), overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: onChanged,
      ),
    );
  }
}

class _UsersBody extends StatelessWidget {
  const _UsersBody({required this.controller});

  final UsersController controller;

  @override
  Widget build(BuildContext context) {
    if (controller.isLoading && controller.users.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    final errorMessage = controller.errorMessage;
    if (errorMessage != null) {
      return _UsersMessage(
        icon: Icons.error_outline,
        title: errorMessage,
        action: FilledButton.icon(
          onPressed: controller.loadUsers,
          icon: const Icon(Icons.refresh),
          label: const Text('Retry'),
        ),
      );
    }

    if (controller.users.isEmpty) {
      return const _UsersMessage(
        icon: Icons.people_alt_outlined,
        title: 'No users found.',
      );
    }

    final users = controller.filteredUsers;
    if (users.isEmpty) {
      return _UsersMessage(
        icon: Icons.filter_alt_off_outlined,
        title: 'No users match the current filters.',
        action: FilledButton.icon(
          onPressed: controller.clearFilters,
          icon: const Icon(Icons.filter_alt_off_outlined),
          label: const Text('Clear filters'),
        ),
      );
    }

    return Column(
      children: [
        const _UsersTableHeader(),
        Expanded(
          child: ListView.separated(
            itemCount: users.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              return _UserRow(
                user: users[index],
                isUpdatingStatus: controller.isUpdatingStatus,
                isUpdatingRole: controller.isUpdatingRole,
                onStatusChanged: (isActive) {
                  controller.updateUserActiveStatus(
                    user: users[index],
                    isActive: isActive,
                  );
                },
                onRoleChanged: (role) =>
                    _changeUserRole(context, controller, users[index], role),
                onTap: () => showUserDetailsDialog(context, users[index]),
              );
            },
          ),
        ),
      ],
    );
  }
}

Future<void> _changeUserRole(
  BuildContext context,
  UsersController controller,
  AdminUser user,
  String role,
) async {
  if (role == user.role) return;

  final grantingOrRevokingAdmin = role == 'admin' || user.role == 'admin';
  if (grantingOrRevokingAdmin) {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(
            role == 'admin' ? 'Grant admin access?' : 'Remove admin access?',
          ),
          content: Text(
            role == 'admin'
                ? '${user.displayName} will be able to sign in to this admin '
                      'console and manage the platform.'
                : '${user.displayName} will lose access to this admin '
                      'console.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Confirm'),
            ),
          ],
        );
      },
    );
    if (confirmed != true) return;
  }

  await controller.updateUserRole(user: user, role: role);
}

class _UsersTableHeader extends StatelessWidget {
  const _UsersTableHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(
        color: Color(0xFFF0F4F2),
        borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
      ),
      child: const Row(
        children: [
          Expanded(flex: 3, child: _HeaderText('User')),
          Expanded(flex: 2, child: _HeaderText('Status')),
          Expanded(flex: 2, child: _HeaderText('Role')),
          Expanded(flex: 2, child: _HeaderText('Gender')),
          Expanded(flex: 3, child: _HeaderText('Phone')),
          Expanded(flex: 2, child: _HeaderText('Joined')),
          Expanded(flex: 2, child: _HeaderText('Subscribed')),
          Expanded(flex: 2, child: _HeaderText('Until')),
          SizedBox(width: 112, child: _HeaderText('Action')),
        ],
      ),
    );
  }
}

class _HeaderText extends StatelessWidget {
  const _HeaderText(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        color: Color(0xFF66736F),
        fontSize: 12,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

class _UserRow extends StatelessWidget {
  const _UserRow({
    required this.user,
    required this.isUpdatingStatus,
    required this.isUpdatingRole,
    required this.onStatusChanged,
    required this.onRoleChanged,
    required this.onTap,
  });

  final AdminUser user;
  final bool isUpdatingStatus;
  final bool isUpdatingRole;
  final ValueChanged<bool> onStatusChanged;
  final ValueChanged<String> onRoleChanged;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 64,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Row(
                    children: [
                      _UserAvatar(user: user),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.displayName,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF17201D),
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              user.shortId,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF66736F),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(flex: 2, child: _StatusChip(isActive: user.isActive)),
                Expanded(
                  flex: 2,
                  child: _RoleChip(
                    role: user.role,
                    isUpdating: isUpdatingRole,
                    onRoleSelected: onRoleChanged,
                  ),
                ),
                Expanded(flex: 2, child: _CellText(user.gender ?? '-')),
                Expanded(flex: 3, child: _CellText(user.phoneNo ?? '-')),
                Expanded(
                  flex: 2,
                  child: _CellText(_formatDate(user.createdAt)),
                ),
                Expanded(
                  flex: 2,
                  child: _SubscriptionChip(isSubscribed: user.isSubscribed),
                ),
                Expanded(
                  flex: 2,
                  child: _CellText(_formatDate(user.subscriptionExpiresAt)),
                ),
                SizedBox(
                  width: 112,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: isUpdatingStatus
                          ? null
                          : () => onStatusChanged(!user.isActive),
                      style: TextButton.styleFrom(
                        foregroundColor: user.isActive
                            ? Theme.of(context).colorScheme.error
                            : const Color(0xFF1F7A64),
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      icon: Icon(
                        user.isActive
                            ? Icons.block_outlined
                            : Icons.check_circle_outline,
                        size: 18,
                      ),
                      label: Text(user.isActive ? 'Deactivate' : 'Activate'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime? value) {
    if (value == null) {
      return '-';
    }

    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');
    return '$day/$month/${value.year}';
  }
}

class _UserAvatar extends StatelessWidget {
  const _UserAvatar({required this.user});

  final AdminUser user;

  @override
  Widget build(BuildContext context) {
    final avatarUrl = user.avatarUrl;

    return CircleAvatar(
      radius: 16,
      backgroundColor: const Color(0xFFBFE8D8),
      backgroundImage: avatarUrl == null || avatarUrl.isEmpty
          ? null
          : NetworkImage(avatarUrl),
      child: avatarUrl == null || avatarUrl.isEmpty
          ? const Icon(Icons.person_outline, color: Color(0xFF14211D), size: 18)
          : null,
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.isActive});

  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isActive ? const Color(0xFFE8F3EF) : const Color(0xFFF4EDEA),
          borderRadius: const BorderRadius.all(Radius.circular(8)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text(
            isActive ? 'Active' : 'Deactivated',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isActive
                  ? const Color(0xFF1F7A64)
                  : const Color(0xFF8A4B38),
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleChip extends StatelessWidget {
  const _RoleChip({
    required this.role,
    required this.isUpdating,
    required this.onRoleSelected,
  });

  final String role;
  final bool isUpdating;
  final ValueChanged<String> onRoleSelected;

  @override
  Widget build(BuildContext context) {
    final isAdmin = role == 'admin';
    final isManageable = UsersController.assignableRoles.contains(role);

    return Align(
      alignment: Alignment.centerLeft,
      child: PopupMenuButton<String>(
        enabled: !isUpdating && isManageable,
        tooltip: isManageable
            ? 'Change role'
            : 'Listener status is managed from the Listeners tab, not here.',
        onSelected: onRoleSelected,
        itemBuilder: (context) => [
          for (final option in UsersController.assignableRoles)
            PopupMenuItem(
              value: option,
              child: Row(
                children: [
                  if (option == role)
                    const Icon(Icons.check, size: 16, color: Color(0xFF1F7A64))
                  else
                    const SizedBox(width: 16),
                  const SizedBox(width: 8),
                  Text(option),
                ],
              ),
            ),
        ],
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: isAdmin ? const Color(0xFFE8F3EF) : const Color(0xFFF0F4F2),
            borderRadius: const BorderRadius.all(Radius.circular(8)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    role,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isAdmin
                          ? const Color(0xFF1F7A64)
                          : const Color(0xFF66736F),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                Icon(
                  Icons.arrow_drop_down,
                  size: 14,
                  color: isAdmin
                      ? const Color(0xFF1F7A64)
                      : const Color(0xFF66736F),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SubscriptionChip extends StatelessWidget {
  const _SubscriptionChip({required this.isSubscribed});

  final bool isSubscribed;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isSubscribed
              ? const Color(0xFFE8F3EF)
              : const Color(0xFFF0F4F2),
          borderRadius: const BorderRadius.all(Radius.circular(8)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          child: Text(
            isSubscribed ? 'Yes' : 'No',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isSubscribed
                  ? const Color(0xFF1F7A64)
                  : const Color(0xFF66736F),
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _CellText extends StatelessWidget {
  const _CellText(this.value);

  final String value;

  @override
  Widget build(BuildContext context) {
    return Text(
      value,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: Color(0xFF3A4541),
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _UsersMessage extends StatelessWidget {
  const _UsersMessage({required this.icon, required this.title, this.action});

  final IconData icon;
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: const Color(0xFF66736F), size: 34),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF66736F),
              fontWeight: FontWeight.w700,
            ),
          ),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}
