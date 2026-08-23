import 'package:flutter/material.dart';

import '../../controllers/community_activities_controller.dart';
import '../../controllers/notifications_controller.dart';
import '../../controllers/users_controller.dart';
import '../../models/admin_user.dart';
import '../../models/community_activity.dart';

enum _TargetMode { user, role, activity, all }

class NotificationsPage extends StatefulWidget {
  NotificationsPage({
    super.key,
    NotificationsController? controller,
    UsersController? usersController,
    CommunityActivitiesController? activitiesController,
  }) : controller = controller ?? NotificationsController(),
       usersController = usersController ?? UsersController(),
       activitiesController =
           activitiesController ?? CommunityActivitiesController();

  final NotificationsController controller;
  final UsersController usersController;
  final CommunityActivitiesController activitiesController;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();

  _TargetMode _targetMode = _TargetMode.all;
  AdminUser? _selectedUser;
  String? _selectedRole;
  int _formResetToken = 0;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleChanged);
    widget.usersController.addListener(_handleChanged);
    widget.activitiesController.addListener(_handleChanged);
    widget.usersController.loadUsers();
    widget.activitiesController.loadActivities();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleChanged);
    widget.usersController.removeListener(_handleChanged);
    widget.activitiesController.removeListener(_handleChanged);
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  void _handleChanged() {
    if (mounted) setState(() {});
  }

  List<AdminUser> get _recipientPool {
    return widget.usersController.users
        .where((user) => user.role != 'admin' && user.isActive)
        .toList();
  }

  List<String> get _roleOptions {
    final roles = {
      for (final user in _recipientPool)
        if (user.role.trim().isNotEmpty) user.role,
    }.toList();
    roles.sort();
    return roles;
  }

  List<String> get _recipientUserIds {
    switch (_targetMode) {
      case _TargetMode.user:
        return _selectedUser == null ? const [] : [_selectedUser!.id];
      case _TargetMode.role:
        if (_selectedRole == null) return const [];
        return [
          for (final user in _recipientPool)
            if (user.role == _selectedRole) user.id,
        ];
      case _TargetMode.activity:
        if (widget.activitiesController.selectedActivityId == null) {
          return const [];
        }
        return [
          for (final participant in widget.activitiesController.participants)
            if (!participant.isCancelled) participant.patientId,
        ];
      case _TargetMode.all:
        return [for (final user in _recipientPool) user.id];
    }
  }

  bool get _canSend {
    if (widget.controller.isSending) return false;
    if (_titleController.text.trim().isEmpty) return false;
    if (_bodyController.text.trim().isEmpty) return false;
    return _recipientUserIds.isNotEmpty;
  }

  Future<void> _handleSend() async {
    final recipientIds = _recipientUserIds;
    final title = _titleController.text.trim();
    final body = _bodyController.text.trim();

    final confirmed = await _confirmSend(
      context,
      recipientCount: recipientIds.length,
      title: title,
      body: body,
    );
    if (confirmed != true) return;
    if (!mounted) return;

    final sentCount = await widget.controller.send(
      userIds: recipientIds,
      title: title,
      body: body,
      mode: switch (_targetMode) {
        _TargetMode.user => 'user',
        _TargetMode.role => 'role',
        _TargetMode.activity => 'activity',
        _TargetMode.all => 'all',
      },
    );

    if (!mounted) return;

    if (sentCount != null) {
      _titleController.clear();
      _bodyController.clear();
      widget.activitiesController.clearSelection();
      setState(() {
        _selectedUser = null;
        _selectedRole = null;
        _formResetToken++;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Notification sent to $sentCount user(s).')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.controller.errorMessage ?? 'Unable to send notification.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final usersController = widget.usersController;
    final activitiesController = widget.activitiesController;
    final recipientCount = _recipientUserIds.length;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Notifications',
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF17201D),
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Send a push and in-app notification to your users.',
                        style: TextStyle(
                          color: Color(0xFF66736F),
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: usersController.isLoading
                      ? null
                      : usersController.loadUsers,
                  tooltip: 'Refresh users',
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Expanded(
              child: SingleChildScrollView(
                child: Card(
                  elevation: 0,
                  color: Colors.white,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(8)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Send to',
                          style: TextStyle(
                            color: Color(0xFF17201D),
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            _TargetModeCard(
                              icon: Icons.person_outline,
                              label: 'Specific User',
                              isSelected: _targetMode == _TargetMode.user,
                              onTap: () => setState(
                                () => _targetMode = _TargetMode.user,
                              ),
                            ),
                            _TargetModeCard(
                              icon: Icons.badge_outlined,
                              label: 'By Role',
                              isSelected: _targetMode == _TargetMode.role,
                              onTap: () => setState(
                                () => _targetMode = _TargetMode.role,
                              ),
                            ),
                            _TargetModeCard(
                              icon: Icons.event_outlined,
                              label: 'By Activity',
                              isSelected: _targetMode == _TargetMode.activity,
                              onTap: () => setState(
                                () => _targetMode = _TargetMode.activity,
                              ),
                            ),
                            _TargetModeCard(
                              icon: Icons.groups_outlined,
                              label: 'All Users',
                              isSelected: _targetMode == _TargetMode.all,
                              onTap: () =>
                                  setState(() => _targetMode = _TargetMode.all),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        if (_targetMode == _TargetMode.activity) ...[
                          if (activitiesController.isLoading &&
                              activitiesController.activities.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: LinearProgressIndicator(),
                            )
                          else if (activitiesController.errorMessage != null)
                            Text(
                              activitiesController.errorMessage!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                                fontWeight: FontWeight.w700,
                              ),
                            )
                          else ...[
                            _ActivityPicker(
                              key: ValueKey(_formResetToken),
                              activities: activitiesController.activities,
                              selectedActivityId:
                                  activitiesController.selectedActivityId,
                              onChanged: (activity) {
                                if (activity != null) {
                                  activitiesController.selectActivity(
                                    activity.id,
                                  );
                                }
                              },
                            ),
                            if (activitiesController.selectedActivity != null)
                              _SelectedActivityPreview(
                                activity:
                                    activitiesController.selectedActivity!,
                                totalParticipants:
                                    activitiesController.participants.length,
                                activeParticipants: activitiesController
                                    .participants
                                    .where((p) => !p.isCancelled)
                                    .length,
                              ),
                          ],
                          const SizedBox(height: 10),
                          _RecipientCountNote(count: recipientCount),
                        ] else if (usersController.isLoading &&
                            usersController.users.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: LinearProgressIndicator(),
                          )
                        else if (usersController.errorMessage != null)
                          Text(
                            usersController.errorMessage!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                              fontWeight: FontWeight.w700,
                            ),
                          )
                        else ...[
                          if (_targetMode == _TargetMode.user)
                            _UserPicker(
                              key: ValueKey(_formResetToken),
                              users: _recipientPool,
                              selectedUser: _selectedUser,
                              onSelected: (user) =>
                                  setState(() => _selectedUser = user),
                            )
                          else if (_targetMode == _TargetMode.role)
                            _RoleDropdown(
                              key: ValueKey(_formResetToken),
                              roles: _roleOptions,
                              selectedRole: _selectedRole,
                              onChanged: (role) =>
                                  setState(() => _selectedRole = role),
                            ),
                          const SizedBox(height: 10),
                          _RecipientCountNote(count: recipientCount),
                        ],
                        const SizedBox(height: 24),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 680),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Title',
                                style: TextStyle(
                                  color: Color(0xFF17201D),
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _titleController,
                                maxLength: 80,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  hintText:
                                      'e.g. Scheduled maintenance tonight',
                                  filled: true,
                                  fillColor: Color(0xFFF8FBF9),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.all(
                                      Radius.circular(8),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              const Text(
                                'Message',
                                style: TextStyle(
                                  color: Color(0xFF17201D),
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _bodyController,
                                minLines: 4,
                                maxLines: 8,
                                maxLength: 500,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  hintText: 'Write the notification message...',
                                  filled: true,
                                  fillColor: Color(0xFFF8FBF9),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.all(
                                      Radius.circular(8),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (controller.errorMessage != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            controller.errorMessage!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                        Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton.icon(
                            onPressed: _canSend ? _handleSend : null,
                            icon: controller.isSending
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.send_outlined),
                            label: Text(
                              controller.isSending
                                  ? 'Sending...'
                                  : 'Send Notification',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TargetModeCard extends StatelessWidget {
  const _TargetModeCard({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 190,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            color: isSelected ? const Color(0xFFEFF7F3) : Colors.white,
            border: Border.all(
              color: isSelected
                  ? const Color(0xFF55C7A1)
                  : const Color(0xFFE7ECE9),
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: const Color(0xFFBFE8D8),
                child: Icon(icon, color: const Color(0xFF14211D), size: 16),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: const Color(0xFF17201D),
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UserPicker extends StatelessWidget {
  const _UserPicker({
    super.key,
    required this.users,
    required this.selectedUser,
    required this.onSelected,
  });

  final List<AdminUser> users;
  final AdminUser? selectedUser;
  final ValueChanged<AdminUser?> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Autocomplete<AdminUser>(
          displayStringForOption: (user) => user.displayName,
          optionsBuilder: (textEditingValue) {
            final query = textEditingValue.text.trim().toLowerCase();
            if (query.isEmpty) return users;
            return users.where(
              (user) =>
                  user.displayName.toLowerCase().contains(query) ||
                  user.id.toLowerCase().contains(query),
            );
          },
          onSelected: onSelected,
          fieldViewBuilder: (context, textController, focusNode, onSubmit) {
            return TextField(
              controller: textController,
              focusNode: focusNode,
              decoration: const InputDecoration(
                hintText: 'Search by name or ID',
                prefixIcon: Icon(Icons.search),
                filled: true,
                fillColor: Color(0xFFF8FBF9),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(8)),
                ),
              ),
            );
          },
          optionsViewBuilder: (context, onSelectedOption, options) {
            final optionList = options.toList();
            return Align(
              alignment: Alignment.topLeft,
              child: Material(
                elevation: 4,
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 420,
                  height: optionList.length > 5
                      ? 260
                      : optionList.length * 56.0,
                  child: ListView.builder(
                    padding: EdgeInsets.zero,
                    itemCount: optionList.length,
                    itemBuilder: (context, index) {
                      final user = optionList[index];
                      return ListTile(
                        dense: true,
                        title: Text(user.displayName),
                        subtitle: Text(user.shortId),
                        onTap: () => onSelectedOption(user),
                      );
                    },
                  ),
                ),
              ),
            );
          },
        ),
        if (selectedUser != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFE8F3EF),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.check_circle,
                  color: Color(0xFF1F7A64),
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Selected: ${selectedUser!.displayName} (${selectedUser!.shortId})',
                    style: const TextStyle(
                      color: Color(0xFF17201D),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => onSelected(null),
                  icon: const Icon(Icons.close, size: 18),
                  tooltip: 'Clear selection',
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _RoleDropdown extends StatelessWidget {
  const _RoleDropdown({
    super.key,
    required this.roles,
    required this.selectedRole,
    required this.onChanged,
  });

  final List<String> roles;
  final String? selectedRole;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      initialValue: selectedRole,
      isExpanded: true,
      decoration: const InputDecoration(
        hintText: 'Select a role',
        filled: true,
        fillColor: Color(0xFFF8FBF9),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
      ),
      items: [
        for (final role in roles)
          DropdownMenuItem(value: role, child: Text(role)),
      ],
      onChanged: onChanged,
    );
  }
}

class _ActivityPicker extends StatelessWidget {
  const _ActivityPicker({
    super.key,
    required this.activities,
    required this.selectedActivityId,
    required this.onChanged,
  });

  final List<CommunityActivity> activities;
  final String? selectedActivityId;
  final ValueChanged<CommunityActivity?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      initialValue: selectedActivityId,
      isExpanded: true,
      decoration: const InputDecoration(
        hintText: 'Select an activity',
        filled: true,
        fillColor: Color(0xFFF8FBF9),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
      ),
      items: [
        for (final activity in activities)
          DropdownMenuItem(
            value: activity.id,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    activity.title.isEmpty
                        ? 'Untitled activity'
                        : activity.title,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                _ActivityStatusBadge(status: activity.status),
              ],
            ),
          ),
      ],
      onChanged: (activityId) {
        if (activityId == null) {
          onChanged(null);
          return;
        }
        for (final activity in activities) {
          if (activity.id == activityId) {
            onChanged(activity);
            return;
          }
        }
        onChanged(null);
      },
    );
  }
}

class _SelectedActivityPreview extends StatelessWidget {
  const _SelectedActivityPreview({
    required this.activity,
    required this.totalParticipants,
    required this.activeParticipants,
  });

  final CommunityActivity activity;
  final int totalParticipants;
  final int activeParticipants;

  @override
  Widget build(BuildContext context) {
    final hasImage = activity.imageUrl?.trim().isNotEmpty == true;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE7ECE9)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasImage)
            Image.network(
              activity.imageUrl!,
              height: 120,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                height: 120,
                width: double.infinity,
                color: const Color(0xFFE7ECE9),
                alignment: Alignment.center,
                child: const Icon(Icons.broken_image_outlined),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        activity.title.isEmpty
                            ? 'Untitled activity'
                            : activity.title,
                        style: const TextStyle(
                          color: Color(0xFF17201D),
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _ActivityStatusBadge(status: activity.status),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  children: [
                    if (activity.venue?.trim().isNotEmpty == true)
                      _IconText(
                        icon: Icons.place_outlined,
                        text: activity.venue!,
                      ),
                    if (activity.eventDate != null)
                      _IconText(
                        icon: Icons.event_outlined,
                        text: _formatEventDate(activity.eventDate!),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: activeParticipants == 0
                        ? const Color(0xFFFFF3CD)
                        : const Color(0xFFE5F6EF),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.groups_outlined,
                        size: 16,
                        color: activeParticipants == 0
                            ? const Color(0xFF8A5A00)
                            : const Color(0xFF1F7A55),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          activeParticipants == 0
                              ? 'No active registrants for this activity yet.'
                              : '$activeParticipants of $totalParticipants '
                                    'registered patient${totalParticipants == 1 ? '' : 's'} will be notified.',
                          style: TextStyle(
                            color: activeParticipants == 0
                                ? const Color(0xFF8A5A00)
                                : const Color(0xFF1F7A55),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityStatusBadge extends StatelessWidget {
  const _ActivityStatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final isPositive = status == 'Active';
    final isNegative = status == 'Cancelled';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isPositive
            ? const Color(0xFFE5F6EF)
            : isNegative
            ? const Color(0xFFFFECEC)
            : const Color(0xFFF1F5F3),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: isPositive
              ? const Color(0xFF1F7A55)
              : isNegative
              ? const Color(0xFFB3261E)
              : const Color(0xFF66736F),
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _IconText extends StatelessWidget {
  const _IconText({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: const Color(0xFF66736F)),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(color: Color(0xFF66736F), fontSize: 12),
        ),
      ],
    );
  }
}

String _formatEventDate(DateTime value) {
  final day = value.day.toString().padLeft(2, '0');
  final month = value.month.toString().padLeft(2, '0');
  return '$day/$month/${value.year}';
}

class _RecipientCountNote extends StatelessWidget {
  const _RecipientCountNote({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          count == 0 ? Icons.info_outline : Icons.people_alt_outlined,
          size: 16,
          color: const Color(0xFF66736F),
        ),
        const SizedBox(width: 6),
        Text(
          count == 0
              ? 'Select a recipient to continue.'
              : 'This will notify $count user${count == 1 ? '' : 's'}.',
          style: const TextStyle(
            color: Color(0xFF66736F),
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

Future<bool?> _confirmSend(
  BuildContext context, {
  required int recipientCount,
  required String title,
  required String body,
}) {
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('Send this notification?'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'This will be sent to $recipientCount user${recipientCount == 1 ? '' : 's'} immediately.',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FBF9),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE7ECE9)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(body),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Send'),
          ),
        ],
      );
    },
  );
}
