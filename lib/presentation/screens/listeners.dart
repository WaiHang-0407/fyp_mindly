import 'package:flutter/material.dart';

import '../../controllers/listeners_controller.dart';
import '../../models/listener_application.dart';
import '../../models/listener_profile.dart';
import '../../models/listener_session.dart';

enum ListenersPageTab { listeners, applications }

enum _ApplicationStatusFilter { pending, approved, rejected }

class ListenersPage extends StatefulWidget {
  ListenersPage({
    super.key,
    ListenersController? controller,
    this.initialTab = ListenersPageTab.listeners,
  }) : controller = controller ?? ListenersController();

  final ListenersController controller;
  final ListenersPageTab initialTab;

  @override
  State<ListenersPage> createState() => _ListenersPageState();
}

class _ListenersPageState extends State<ListenersPage> {
  final _searchController = TextEditingController();
  late ListenersPageTab _tab = widget.initialTab;
  _ApplicationStatusFilter _applicationFilter =
      _ApplicationStatusFilter.pending;
  String? _selectedListenerId;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleControllerChanged);
    _searchController.addListener(_handleSearchChanged);
    widget.controller.loadListeners();
    widget.controller.loadApplications();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChanged);
    _searchController.removeListener(_handleSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _handleControllerChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _handleSearchChanged() {
    widget.controller.updateListenerSearchQuery(_searchController.text);
  }

  void _selectListener(ListenerProfile listener) {
    setState(() => _selectedListenerId = listener.id);
    widget.controller.loadListenerSessions(listener.id);
  }

  Future<void> _refresh() async {
    await Future.wait([
      widget.controller.loadListeners(),
      widget.controller.loadApplications(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final isLoading =
        controller.isLoadingListeners || controller.isLoadingApplications;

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
                        'Listeners',
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF17201D),
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Manage listener profiles and review pending applications.',
                        style: TextStyle(
                          color: Color(0xFF66736F),
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton.filled(
                  onPressed: isLoading ? null : _refresh,
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _TabSwitcher(
              selected: _tab,
              listenerCount: controller.listeners.length,
              pendingCount: controller.pendingApplicationCount,
              onSelected: (tab) => setState(() => _tab = tab),
            ),
            const SizedBox(height: 18),
            Expanded(
              child: _tab == ListenersPageTab.listeners
                  ? _ListenersTabBody(
                      controller: controller,
                      searchController: _searchController,
                      selectedListenerId: _selectedListenerId,
                      onSelected: _selectListener,
                    )
                  : _ApplicationsTabBody(
                      controller: controller,
                      filter: _applicationFilter,
                      onFilterChanged: (filter) =>
                          setState(() => _applicationFilter = filter),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TabSwitcher extends StatelessWidget {
  const _TabSwitcher({
    required this.selected,
    required this.listenerCount,
    required this.pendingCount,
    required this.onSelected,
  });

  final ListenersPageTab selected;
  final int listenerCount;
  final int pendingCount;
  final ValueChanged<ListenersPageTab> onSelected;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<ListenersPageTab>(
      segments: [
        ButtonSegment(
          value: ListenersPageTab.listeners,
          icon: const Icon(Icons.headset_mic_outlined),
          label: Text('Listeners ($listenerCount)'),
        ),
        ButtonSegment(
          value: ListenersPageTab.applications,
          icon: const Icon(Icons.assignment_outlined),
          label: Text('Applications ($pendingCount pending)'),
        ),
      ],
      selected: {selected},
      onSelectionChanged: (selection) => onSelected(selection.first),
    );
  }
}

class _ListenerSortDropdown extends StatelessWidget {
  const _ListenerSortDropdown({required this.value, required this.onChanged});

  final ListenerSortOption value;
  final ValueChanged<ListenerSortOption> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 210,
      child: DropdownButtonFormField<ListenerSortOption>(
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
            value: ListenerSortOption.alphabetical,
            child: Text('Name (A-Z)'),
          ),
          DropdownMenuItem(
            value: ListenerSortOption.reviews,
            child: Text('Best reviews first'),
          ),
          DropdownMenuItem(
            value: ListenerSortOption.newest,
            child: Text('Newest'),
          ),
          DropdownMenuItem(
            value: ListenerSortOption.oldest,
            child: Text('Oldest'),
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

// ---------------------------------------------------------------------------
// Listeners tab
// ---------------------------------------------------------------------------

class _ListenersTabBody extends StatelessWidget {
  const _ListenersTabBody({
    required this.controller,
    required this.searchController,
    required this.selectedListenerId,
    required this.onSelected,
  });

  final ListenersController controller;
  final TextEditingController searchController;
  final String? selectedListenerId;
  final ValueChanged<ListenerProfile> onSelected;

  ListenerProfile? _selectedListener(List<ListenerProfile> listeners) {
    final id = selectedListenerId;
    if (id == null) return null;
    for (final listener in listeners) {
      if (listener.id == id) return listener;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (controller.isLoadingListeners && controller.listeners.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    final errorMessage = controller.listenersErrorMessage;
    if (errorMessage != null && controller.listeners.isEmpty) {
      return _PanelMessage(icon: Icons.error_outline, title: errorMessage);
    }

    final listeners = controller.filteredListeners;
    final selectedListener = _selectedListener(listeners);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: searchController,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search by name, ID, status, or bio',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(8)),
                    borderSide: BorderSide.none,
                  ),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 12),
            _ListenerSortDropdown(
              value: controller.listenerSort,
              onChanged: controller.updateListenerSort,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Expanded(
          child: listeners.isEmpty
              ? const _PanelMessage(
                  icon: Icons.headset_mic_outlined,
                  title: 'No listeners found.',
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 3,
                      child: _ListenersTable(
                        listeners: listeners,
                        selectedListenerId: selectedListenerId,
                        onSelected: onSelected,
                      ),
                    ),
                    const SizedBox(width: 22),
                    Expanded(
                      flex: 2,
                      child: selectedListener == null
                          ? const Card(
                              elevation: 0,
                              color: Colors.white,
                              child: Center(child: Text('Select a listener.')),
                            )
                          : _ListenerDetailCard(
                              listener: selectedListener,
                              controller: controller,
                            ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _ListenersTable extends StatelessWidget {
  const _ListenersTable({
    required this.listeners,
    required this.selectedListenerId,
    required this.onSelected,
  });

  final List<ListenerProfile> listeners;
  final String? selectedListenerId;
  final ValueChanged<ListenerProfile> onSelected;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: constraints.maxWidth),
              child: DataTable(
                columnSpacing: 18,
                horizontalMargin: 12,
                headingRowHeight: 42,
                dataRowMinHeight: 52,
                dataRowMaxHeight: 52,
                showCheckboxColumn: false,
                headingTextStyle: const TextStyle(
                  color: Color(0xFF3A4541),
                  fontWeight: FontWeight.w800,
                ),
                columns: const [
                  DataColumn(label: Text('Listener')),
                  DataColumn(label: Text('Status')),
                  DataColumn(label: Text('Rating')),
                  DataColumn(label: Text('Sessions')),
                  DataColumn(label: Text('Reviews')),
                  DataColumn(label: Text('Joined')),
                ],
                rows: [
                  for (final listener in listeners)
                    DataRow(
                      selected: listener.id == selectedListenerId,
                      onSelectChanged: (_) => onSelected(listener),
                      cells: [
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _ListenerAvatar(listener: listener),
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 130,
                                child: Text(
                                  listener.displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        DataCell(_StatusChip(label: listener.status)),
                        DataCell(Text(_formatRating(listener))),
                        DataCell(Text('${listener.totalSessions}')),
                        DataCell(Text('${listener.totalReviews}')),
                        DataCell(Text(_formatDate(listener.createdAt))),
                      ],
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ListenerAvatar extends StatelessWidget {
  const _ListenerAvatar({required this.listener});

  final ListenerProfile listener;

  @override
  Widget build(BuildContext context) {
    final avatarUrl = listener.displayAvatarUrl;

    return CircleAvatar(
      radius: 16,
      backgroundColor: const Color(0xFFBFE8D8),
      backgroundImage: avatarUrl == null ? null : NetworkImage(avatarUrl),
      child: avatarUrl == null
          ? const Icon(
              Icons.headset_mic_outlined,
              color: Color(0xFF14211D),
              size: 16,
            )
          : null,
    );
  }
}

class _ListenerDetailCard extends StatelessWidget {
  const _ListenerDetailCard({required this.listener, required this.controller});

  final ListenerProfile listener;
  final ListenersController controller;

  @override
  Widget build(BuildContext context) {
    final sessionsLoaded =
        controller.sessionsLoadedForListenerId == listener.id;
    final sessions = sessionsLoaded ? controller.selectedSessions : const [];

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: const Color(0xFFBFE8D8),
                backgroundImage: listener.displayAvatarUrl == null
                    ? null
                    : NetworkImage(listener.displayAvatarUrl!),
                child: listener.displayAvatarUrl == null
                    ? const Icon(
                        Icons.headset_mic_outlined,
                        color: Color(0xFF14211D),
                        size: 22,
                      )
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  listener.displayName,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF17201D),
                  ),
                ),
              ),
              _StatusChip(label: listener.status),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (listener.isSuspended)
                FilledButton.icon(
                  onPressed: controller.isUpdatingListenerStatus
                      ? null
                      : () => _reactivate(context, listener, controller),
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('Reactivate listener'),
                )
              else
                OutlinedButton.icon(
                  onPressed: controller.isUpdatingListenerStatus
                      ? null
                      : () => _deactivate(context, listener, controller),
                  icon: const Icon(Icons.person_off_outlined),
                  label: const Text('Deactivate listener'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          _DetailRow(label: 'Rating', value: _formatRating(listener)),
          _DetailRow(
            label: 'Total sessions',
            value: '${listener.totalSessions}',
          ),
          _DetailRow(label: 'Total reviews', value: '${listener.totalReviews}'),
          _DetailRow(
            label: 'Gender',
            value: listener.gender?.trim().isNotEmpty == true
                ? listener.gender!
                : null,
          ),
          _DetailRow(label: 'Phone', value: listener.phoneNo),
          _DetailRow(
            label: 'Joined on',
            value: _formatDate(listener.createdAt),
          ),
          _DetailRow(label: 'Bio', value: listener.bio),
          _DetailRow(
            label: 'Introduction',
            value: listener.introductionMessage,
          ),
          if (listener.isSuspended) ...[
            _DetailRow(
              label: 'Deactivation reason',
              value: listener.deactivatedReason,
            ),
            _DetailRow(
              label: 'Deactivated on',
              value: _formatDateTime(listener.deactivatedAt),
            ),
          ],
          const Divider(height: 28),
          Row(
            children: [
              const Icon(
                Icons.history_outlined,
                color: Color(0xFF1F7A64),
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                'Session history (${sessions.length})',
                style: const TextStyle(
                  color: Color(0xFF17201D),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (controller.isLoadingSessions && !sessionsLoaded)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (controller.sessionsErrorMessage != null && !sessionsLoaded)
            Text(
              controller.sessionsErrorMessage!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            )
          else if (sessionsLoaded && sessions.isEmpty)
            const Text(
              'No sessions yet.',
              style: TextStyle(
                color: Color(0xFF66736F),
                fontWeight: FontWeight.w700,
              ),
            )
          else
            for (final session in sessions) _SessionTile(session: session),
        ],
      ),
    );
  }

  Future<void> _deactivate(
    BuildContext context,
    ListenerProfile listener,
    ListenersController controller,
  ) async {
    final reason = await _showReasonDialog(
      context,
      title: 'Deactivate Listener',
      hintText: 'Explain why ${listener.displayName} is being deactivated...',
      validationMessage: 'A reason is required to deactivate a listener.',
      confirmLabel: 'Deactivate listener',
      confirmIcon: Icons.person_off_outlined,
    );
    if (reason == null) return;

    final success = await controller.deactivateListener(
      listener: listener,
      reason: reason,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Listener deactivated and notified.'
              : controller.listenersErrorMessage ??
                    'Unable to deactivate this listener.',
        ),
      ),
    );
  }

  Future<void> _reactivate(
    BuildContext context,
    ListenerProfile listener,
    ListenersController controller,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reactivate listener?'),
        content: Text(
          '${listener.displayName} will be able to accept sessions again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Reactivate'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final success = await controller.reactivateListener(listener);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Listener reactivated and notified.'
              : controller.listenersErrorMessage ??
                    'Unable to reactivate this listener.',
        ),
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({required this.session});

  final ListenerSession session;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F7F8),
        border: Border.all(color: const Color(0xFFE8ECEA)),
        borderRadius: const BorderRadius.all(Radius.circular(8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  session.displayPatientName,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              _StatusChip(label: session.status),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${_formatDateTime(session.startedAt)} - '
            '${session.endedAt == null ? 'ongoing' : _formatDateTime(session.endedAt)}',
            style: const TextStyle(color: Color(0xFF66736F), fontSize: 12),
          ),
          if (session.isRated) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.star, color: Color(0xFFCC9A06), size: 16),
                const SizedBox(width: 4),
                Text(
                  '${session.patientRating}/5',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ],
            ),
            if ((session.patientRemark ?? '').trim().isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                '"${session.patientRemark!.trim()}"',
                style: const TextStyle(
                  color: Color(0xFF3A4541),
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Applications tab
// ---------------------------------------------------------------------------

class _ApplicationsTabBody extends StatelessWidget {
  const _ApplicationsTabBody({
    required this.controller,
    required this.filter,
    required this.onFilterChanged,
  });

  final ListenersController controller;
  final _ApplicationStatusFilter filter;
  final ValueChanged<_ApplicationStatusFilter> onFilterChanged;

  bool _matchesFilter(ListenerApplication application) {
    return switch (filter) {
      _ApplicationStatusFilter.pending => application.isPending,
      _ApplicationStatusFilter.approved => application.isApproved,
      _ApplicationStatusFilter.rejected => application.isRejected,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (controller.isLoadingApplications && controller.applications.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    final errorMessage = controller.applicationsErrorMessage;
    if (errorMessage != null && controller.applications.isEmpty) {
      return _PanelMessage(icon: Icons.error_outline, title: errorMessage);
    }

    final applications = controller.applications.where(_matchesFilter).toList()
      ..sort((a, b) {
        final left = a.submittedAt ?? a.createdAt;
        final right = b.submittedAt ?? b.createdAt;
        if (left == null || right == null) return 0;
        return right.compareTo(left);
      });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SegmentedButton<_ApplicationStatusFilter>(
          segments: [
            ButtonSegment(
              value: _ApplicationStatusFilter.pending,
              label: Text('Pending (${controller.pendingApplicationCount})'),
            ),
            ButtonSegment(
              value: _ApplicationStatusFilter.approved,
              label: Text('Approved (${controller.approvedApplicationCount})'),
            ),
            ButtonSegment(
              value: _ApplicationStatusFilter.rejected,
              label: Text('Rejected (${controller.rejectedApplicationCount})'),
            ),
          ],
          selected: {filter},
          onSelectionChanged: (selection) => onFilterChanged(selection.first),
        ),
        if (controller.applicationsErrorMessage != null) ...[
          const SizedBox(height: 10),
          Text(
            controller.applicationsErrorMessage!,
            style: TextStyle(
              color: Theme.of(context).colorScheme.error,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
        const SizedBox(height: 16),
        Expanded(
          child: applications.isEmpty
              ? const _PanelMessage(
                  icon: Icons.assignment_outlined,
                  title: 'No applications in this category.',
                )
              : _ApplicationsTable(
                  applications: applications,
                  controller: controller,
                ),
        ),
      ],
    );
  }
}

class _ApplicationsTable extends StatelessWidget {
  const _ApplicationsTable({
    required this.applications,
    required this.controller,
  });

  final List<ListenerApplication> applications;
  final ListenersController controller;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: constraints.maxWidth),
              child: DataTable(
                columnSpacing: 18,
                horizontalMargin: 12,
                headingRowHeight: 42,
                dataRowMinHeight: 52,
                dataRowMaxHeight: 52,
                showCheckboxColumn: false,
                headingTextStyle: const TextStyle(
                  color: Color(0xFF3A4541),
                  fontWeight: FontWeight.w800,
                ),
                columns: const [
                  DataColumn(label: Text('Applicant')),
                  DataColumn(label: Text('Gender')),
                  DataColumn(label: Text('Age')),
                  DataColumn(label: Text('Occupation')),
                  DataColumn(label: Text('Submitted')),
                  DataColumn(label: Text('Status')),
                ],
                rows: [
                  for (final application in applications)
                    DataRow(
                      onSelectChanged: (_) => _showApplicationDetails(
                        context,
                        application: application,
                        controller: controller,
                      ),
                      cells: [
                        DataCell(
                          SizedBox(
                            width: 150,
                            child: Text(
                              application.fullName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        DataCell(Text(application.gender)),
                        DataCell(Text(application.age?.toString() ?? '-')),
                        DataCell(Text(application.occupation ?? '-')),
                        DataCell(Text(_formatDate(application.submittedAt))),
                        DataCell(_StatusChip(label: application.status)),
                      ],
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

Future<void> _showApplicationDetails(
  BuildContext context, {
  required ListenerApplication application,
  required ListenersController controller,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _ApplicationDetailDialog(
      application: application,
      controller: controller,
    ),
  );
}

class _ApplicationDetailDialog extends StatelessWidget {
  const _ApplicationDetailDialog({
    required this.application,
    required this.controller,
  });

  final ListenerApplication application;
  final ListenersController controller;

  Future<void> _approve(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Approve application?'),
        content: Text(
          'This will activate ${application.fullName} as a listener.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Approve'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final success = await controller.approveApplication(application);
    if (!context.mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Application approved.'
              : controller.applicationsErrorMessage ??
                    'Unable to approve application.',
        ),
      ),
    );
  }

  Future<void> _deny(BuildContext context) async {
    final reason = await _showDenyReasonDialog(context);
    if (reason == null) return;

    final success = await controller.rejectApplication(
      application: application,
      reason: reason,
    );
    if (!context.mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Application denied.'
              : controller.applicationsErrorMessage ??
                    'Unable to deny application.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 760),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      application.fullName,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  _StatusChip(label: application.status),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Listener application',
                style: TextStyle(color: Color(0xFF66736F)),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ListView(
                  children: [
                    _DetailRow(label: 'Gender', value: application.gender),
                    _DetailRow(
                      label: 'Date of birth',
                      value: _formatDate(application.dob),
                    ),
                    _DetailRow(
                      label: 'Current status',
                      value: application.currentStatus,
                    ),
                    _DetailRow(
                      label: 'Institution',
                      value: application.institution,
                    ),
                    _DetailRow(label: 'Course', value: application.course),
                    _DetailRow(
                      label: 'Occupation',
                      value: application.occupation,
                    ),
                    _DetailRow(label: 'Industry', value: application.industry),
                    _DetailRow(label: 'Phone', value: application.phoneNo),
                    const Divider(height: 24),
                    _DetailRow(
                      label: 'Previous support experience',
                      value: application.previousSupportExperience
                          ? (application.previousSupportExperienceDescription ??
                                'Yes')
                          : 'No',
                    ),
                    _DetailRow(
                      label: 'Personal challenges',
                      value: application.personalChallenges
                          ? (application.personalChallengesDescription ?? 'Yes')
                          : 'No',
                    ),
                    _DetailRow(
                      label: 'Relevant training',
                      value: application.relevantTraining
                          ? (application.relevantTrainingDescription ?? 'Yes')
                          : 'No',
                    ),
                    _DetailRow(
                      label: 'Comfortable with emotional support',
                      value: application.comfortableWithEmotionalSupport
                          ? 'Yes'
                          : 'No',
                    ),
                    _DetailRow(
                      label: 'Agrees to confidentiality',
                      value: application.agreesConfidentiality ? 'Yes' : 'No',
                    ),
                    _DetailRow(
                      label: 'Understands listener boundaries',
                      value: application.understandsListenerBoundaries
                          ? 'Yes'
                          : 'No',
                    ),
                    if ((application.documentUrl ?? '').isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(
                              width: 190,
                              child: Text(
                                'Supporting document',
                                style: TextStyle(
                                  color: Color(0xFF66736F),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Expanded(
                              child: InkWell(
                                onTap: () => showDialog<void>(
                                  context: context,
                                  builder: (_) => _DocumentPreviewDialog(
                                    documentUrl: application.documentUrl!,
                                    documentName: application.documentName,
                                  ),
                                ),
                                child: Text(
                                  application.documentName ?? 'View document',
                                  style: const TextStyle(
                                    color: Color(0xFF1F7A64),
                                    fontWeight: FontWeight.w700,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    _DetailRow(
                      label: 'Submitted on',
                      value: _formatDateTime(application.submittedAt),
                    ),
                    if (application.reviewedAt != null)
                      _DetailRow(
                        label: 'Reviewed on',
                        value: _formatDateTime(application.reviewedAt),
                      ),
                    if ((application.rejectionReason ?? '').isNotEmpty)
                      _DetailRow(
                        label: 'Rejection reason',
                        value: application.rejectionReason,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Close'),
                  ),
                  if (application.isPending) ...[
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      onPressed: controller.isReviewing
                          ? null
                          : () => _deny(context),
                      icon: const Icon(Icons.close),
                      label: const Text('Deny'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.icon(
                      onPressed: controller.isReviewing
                          ? null
                          : () => _approve(context),
                      icon: const Icon(Icons.check),
                      label: const Text('Approve'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DocumentPreviewDialog extends StatelessWidget {
  const _DocumentPreviewDialog({required this.documentUrl, this.documentName});

  final String documentUrl;
  final String? documentName;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(documentName ?? 'Supporting document'),
      content: SizedBox(width: 420, child: SelectableText(documentUrl)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

Future<String?> _showDenyReasonDialog(BuildContext context) {
  return _showReasonDialog(
    context,
    title: 'Deny Application',
    hintText: 'Explain why this application is being denied...',
    validationMessage: 'A reason is required to deny this application.',
    confirmLabel: 'Deny application',
    confirmIcon: Icons.close,
  );
}

Future<String?> _showReasonDialog(
  BuildContext context, {
  required String title,
  required String hintText,
  required String validationMessage,
  required String confirmLabel,
  required IconData confirmIcon,
}) {
  final reasonController = TextEditingController();

  return showDialog<String>(
    context: context,
    builder: (dialogContext) {
      String? validationError;
      return StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: Text(title),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Reason (required)',
                    style: TextStyle(
                      color: Color(0xFF66736F),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: reasonController,
                    minLines: 3,
                    maxLines: 5,
                    decoration: InputDecoration(
                      hintText: hintText,
                      border: const OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(8)),
                      ),
                      errorText: validationError,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton.icon(
                onPressed: () {
                  final reason = reasonController.text.trim();
                  if (reason.isEmpty) {
                    setState(() {
                      validationError = validationMessage;
                    });
                    return;
                  }
                  Navigator.of(dialogContext).pop(reason);
                },
                icon: Icon(confirmIcon),
                label: Text(confirmLabel),
              ),
            ],
          );
        },
      );
    },
  ).whenComplete(reasonController.dispose);
}

// ---------------------------------------------------------------------------
// Shared widgets
// ---------------------------------------------------------------------------

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final displayValue = value?.trim();

    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 190,
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF66736F),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              displayValue == null || displayValue.isEmpty ? '-' : displayValue,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _PanelMessage extends StatelessWidget {
  const _PanelMessage({required this.icon, required this.title});

  final IconData icon;
  final String title;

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
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = switch (label) {
      'available' || 'approved' || 'active' || 'accepted' => (
        background: const Color(0xFFE8F3EF),
        foreground: const Color(0xFF1F7A64),
      ),
      'pending' => (
        background: const Color(0xFFFFF3D6),
        foreground: const Color(0xFF8A5A00),
      ),
      'rejected' || 'cancelled' || 'suspended' => (
        background: const Color(0xFFF4EDEA),
        foreground: const Color(0xFF8A4B38),
      ),
      _ => (
        background: const Color(0xFFF0F4F2),
        foreground: const Color(0xFF66736F),
      ),
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: const BorderRadius.all(Radius.circular(8)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Text(
          _capitalize(label),
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: colors.foreground,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

String _capitalize(String value) {
  if (value.isEmpty) return value;
  return value[0].toUpperCase() + value.substring(1);
}

String _formatRating(ListenerProfile listener) {
  if (listener.totalReviews <= 0 || listener.rating == null) {
    return 'No ratings yet';
  }
  return '${listener.rating!.toStringAsFixed(1)} ★';
}

String _formatDate(DateTime? value) {
  if (value == null) return '-';
  final day = value.day.toString().padLeft(2, '0');
  final month = value.month.toString().padLeft(2, '0');
  return '$day/$month/${value.year}';
}

String _formatDateTime(DateTime? value) {
  if (value == null) return '-';
  final date = _formatDate(value);
  final hour = value.hour.toString().padLeft(2, '0');
  final minute = value.minute.toString().padLeft(2, '0');
  return '$date $hour:$minute';
}
