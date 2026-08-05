import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../controllers/admin_activity_logs_controller.dart';
import '../../models/activity_path.dart';
import '../../models/admin_activity_log.dart';
import '../../models/admin_community_post.dart';
import '../../models/community_activity.dart';

class AdminActivityLogsPage extends StatefulWidget {
  AdminActivityLogsPage({super.key, AdminActivityLogsController? controller})
    : controller = controller ?? AdminActivityLogsController();

  final AdminActivityLogsController controller;

  @override
  State<AdminActivityLogsPage> createState() => _AdminActivityLogsPageState();
}

class _AdminActivityLogsPageState extends State<AdminActivityLogsPage> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleControllerChanged);
    widget.controller.loadLogs();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChanged);
    super.dispose();
  }

  void _handleControllerChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;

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
                        'Activity Logs',
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF17201D),
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Review recent admin actions across the dashboard.',
                        style: TextStyle(
                          color: Color(0xFF66736F),
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: controller.isLoading ? null : controller.loadLogs,
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            if (controller.errorMessage != null) ...[
              const SizedBox(height: 14),
              Text(
                controller.errorMessage!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            const SizedBox(height: 22),
            Expanded(
              child: Card(
                elevation: 0,
                color: Colors.white,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(Radius.circular(8)),
                ),
                child: controller.isLoading && controller.logs.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : controller.logs.isEmpty
                    ? const Center(child: Text('No admin activity logs yet.'))
                    : ListView.separated(
                        padding: const EdgeInsets.all(20),
                        itemCount: controller.logs.length,
                        separatorBuilder: (_, __) => const Divider(height: 24),
                        itemBuilder: (context, index) {
                          return _AdminActivityLogRow(
                            log: controller.logs[index],
                            controller: controller,
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminActivityLogRow extends StatelessWidget {
  const _AdminActivityLogRow({required this.log, required this.controller});

  final AdminActivityLog log;
  final AdminActivityLogsController controller;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: () => _showDetails(context, controller),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: const Color(0xFFBFE8D8),
                child: Icon(
                  _iconFor(log.action),
                  color: const Color(0xFF14211D),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _actionLabel(log.action),
                      style: const TextStyle(
                        color: Color(0xFF17201D),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (log.targetType?.trim().isNotEmpty == true)
                          _LogChip(log.targetType!.replaceAll('_', ' ')),
                        if (log.targetId?.trim().isNotEmpty == true)
                          _LogChip(_shortId(log.targetId!)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                _formatDate(log.createdAt),
                style: const TextStyle(color: Color(0xFF66736F), fontSize: 12),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right,
                color: Color(0xFF9AA7A2),
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showDetails(
    BuildContext context,
    AdminActivityLogsController controller,
  ) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Activity Log Details'),
          content: SizedBox(
            width: 760,
            height: 680,
            child: FutureBuilder<AdminActivityLogTargetDetails?>(
              future: controller.loadTargetDetails(log),
              builder: (context, snapshot) {
                return _ActivityLogDetailsContent(
                  log: log,
                  targetDetails: snapshot.data,
                  isLoading:
                      snapshot.connectionState == ConnectionState.waiting,
                  hasError: snapshot.hasError,
                  actionLabel: _actionLabel(log.action),
                  formattedDate: _formatDate(log.createdAt),
                );
              },
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  IconData _iconFor(String action) {
    if (action.contains('deleted') || action.contains('deactivated')) {
      return Icons.delete_outline;
    }
    if (action.contains('archived')) return Icons.archive_outlined;
    if (action.contains('updated')) return Icons.edit_outlined;
    if (action.contains('restored') || action.contains('unarchived')) {
      return Icons.restore_outlined;
    }
    if (action.contains('user')) return Icons.people_alt_outlined;
    return Icons.history_outlined;
  }

  String _actionLabel(String action) {
    return action
        .split('_')
        .where((part) => part.isNotEmpty)
        .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
        .join(' ');
  }

  String _shortId(String id) {
    if (id.length <= 8) return id;
    return '${id.substring(0, 8)}...';
  }

  String _formatDate(DateTime? value) {
    if (value == null) return '-';

    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '$day/$month/${value.year} $hour:$minute';
  }
}

class _ActivityLogDetailsContent extends StatelessWidget {
  const _ActivityLogDetailsContent({
    required this.log,
    required this.targetDetails,
    required this.isLoading,
    required this.hasError,
    required this.actionLabel,
    required this.formattedDate,
  });

  final AdminActivityLog log;
  final AdminActivityLogTargetDetails? targetDetails;
  final bool isLoading;
  final bool hasError;
  final String actionLabel;
  final String formattedDate;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _LogHeaderCard(
            log: log,
            actionLabel: actionLabel,
            formattedDate: formattedDate,
          ),
          const SizedBox(height: 18),
          if (isLoading)
            const Center(child: CircularProgressIndicator())
          else if (hasError)
            const _EmptyDetailsMessage('Unable to load target details.')
          else if (targetDetails == null)
            const _EmptyDetailsMessage(
              'This log does not have a target record.',
            )
          else
            _TargetDetailsView(details: targetDetails!),
        ],
      ),
    );
  }
}

String _formatDate(DateTime? value) {
  if (value == null) return '-';

  final day = value.day.toString().padLeft(2, '0');
  final month = value.month.toString().padLeft(2, '0');
  final hour = value.hour.toString().padLeft(2, '0');
  final minute = value.minute.toString().padLeft(2, '0');
  return '$day/$month/${value.year} $hour:$minute';
}

class _TargetDetailsView extends StatelessWidget {
  const _TargetDetailsView({required this.details});

  final AdminActivityLogTargetDetails details;

  @override
  Widget build(BuildContext context) {
    if (details.postDetails != null) {
      return _LogPostDetails(details: details.postDetails!);
    }
    if (details.comment != null) {
      return _LogCommentDetails(
        comment: details.comment!,
        relatedPost: details.relatedPost,
        fields: details.fields,
      );
    }
    if (details.report != null) {
      return _LogReportDetails(report: details.report!);
    }

    return _GenericFieldsView(
      title: details.title,
      targetType: details.targetType,
      fields: details.fields,
    );
  }
}

class _LogReportDetails extends StatelessWidget {
  const _LogReportDetails({required this.report});

  final AdminCommunityReport report;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFE7ECE9)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ReportAvatar(
                name: report.displayReporter,
                imageUrl: report.reporterAvatarUrl,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Reported by ${report.displayReporter}',
                      style: const TextStyle(
                        color: Color(0xFF17201D),
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _formatDate(report.createdAt),
                      style: const TextStyle(
                        color: Color(0xFF66736F),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              _ReportTargetTypeChip(targetType: report.targetType),
              const SizedBox(width: 8),
              _ReportStatusPill(status: report.status),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _ContentBlock(title: 'Report Reason', value: report.reason),
        const SizedBox(height: 16),
        const Text(
          'Reported Content',
          style: TextStyle(
            color: Color(0xFF17201D),
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        if (report.post != null)
          _LogReportedPostCard(post: report.post!)
        else if (report.comment != null)
          _CommentCard(comment: report.comment!)
        else if (report.activity != null)
          _LogReportedActivityCard(activity: report.activity!)
        else if (report.activityPath != null)
          _LogReportedActivityPathCard(activityPath: report.activityPath!)
        else
          const _EmptyDetailsMessage(
            'The reported content is no longer available.',
          ),
        const SizedBox(height: 16),
        _DetailsSection(
          title: 'Resolution',
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _MetaPill(
                  label: 'Reviewed By',
                  value: report.reviewedBy ?? '-',
                  copyable: report.reviewedBy != null,
                ),
                _MetaPill(
                  label: 'Resolution',
                  value: report.resolutionAction ?? '-',
                ),
                _MetaPill(
                  label: 'Resolved At',
                  value: _formatDate(report.resolvedAt),
                ),
              ],
            ),
            if (report.resolutionNote?.trim().isNotEmpty == true) ...[
              const SizedBox(height: 12),
              _ContentBlock(
                title: 'Resolution Note',
                value: report.resolutionNote!,
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _ReportAvatar extends StatelessWidget {
  const _ReportAvatar({required this.name, required this.imageUrl});

  final String name;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final hasImage = imageUrl?.trim().isNotEmpty == true;

    return CircleAvatar(
      radius: 20,
      backgroundColor: const Color(0xFFBFE8D8),
      backgroundImage: hasImage ? NetworkImage(imageUrl!) : null,
      child: hasImage
          ? null
          : Text(
              name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase(),
              style: const TextStyle(
                color: Color(0xFF14211D),
                fontWeight: FontWeight.w800,
              ),
            ),
    );
  }
}

class _ReportTargetTypeChip extends StatelessWidget {
  const _ReportTargetTypeChip({required this.targetType});

  final String targetType;

  @override
  Widget build(BuildContext context) {
    final (icon, color, background) = switch (targetType) {
      'Post' => (
        Icons.article_outlined,
        const Color(0xFF1F7A55),
        const Color(0xFFE5F6EF),
      ),
      'Comment' => (
        Icons.chat_bubble_outline,
        const Color(0xFF4256A6),
        const Color(0xFFEFF3FF),
      ),
      'Activity' => (
        Icons.event_outlined,
        const Color(0xFF8A5A00),
        const Color(0xFFFFF3CD),
      ),
      'Activity Path' => (
        Icons.route_outlined,
        const Color(0xFF6A3FA0),
        const Color(0xFFF1E9FB),
      ),
      _ => (
        Icons.help_outline,
        const Color(0xFF66736F),
        const Color(0xFFF1F5F3),
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            targetType,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportStatusPill extends StatelessWidget {
  const _ReportStatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final normalized = status.toLowerCase();
    final color = normalized == 'pending'
        ? const Color(0xFF8A5A00)
        : normalized == 'dismissed'
        ? const Color(0xFF66736F)
        : const Color(0xFF1F7A55);
    final background = normalized == 'pending'
        ? const Color(0xFFFFF3CD)
        : normalized == 'dismissed'
        ? const Color(0xFFF1F5F3)
        : const Color(0xFFE5F6EF);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _LogReportedPostCard extends StatelessWidget {
  const _LogReportedPostCard({required this.post});

  final AdminCommunityPost post;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE7ECE9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ReportAvatar(name: post.displayAuthor, imageUrl: post.authorAvatarUrl),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      post.displayAuthor,
                      style: const TextStyle(
                        color: Color(0xFF17201D),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      _formatDate(post.createdAt),
                      style: const TextStyle(
                        color: Color(0xFF66736F),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              _GenericStatusBadge(status: post.status),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            post.content,
            style: const TextStyle(color: Color(0xFF17201D), height: 1.4),
          ),
          if (post.imageUrls.isNotEmpty) ...[
            const SizedBox(height: 12),
            _ImageGrid(imageUrls: post.imageUrls),
          ],
        ],
      ),
    );
  }
}

class _LogReportedActivityCard extends StatelessWidget {
  const _LogReportedActivityCard({required this.activity});

  final CommunityActivity activity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE7ECE9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  activity.title.isEmpty ? 'Untitled activity' : activity.title,
                  style: const TextStyle(
                    color: Color(0xFF17201D),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _GenericStatusBadge(status: activity.status),
            ],
          ),
          if (activity.venue?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 8),
            Text(
              activity.venue!,
              style: const TextStyle(color: Color(0xFF66736F), fontSize: 12),
            ),
          ],
          if (activity.description?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 10),
            Text(
              activity.description!,
              style: const TextStyle(color: Color(0xFF17201D), height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}

class _LogReportedActivityPathCard extends StatelessWidget {
  const _LogReportedActivityPathCard({required this.activityPath});

  final ActivityPath activityPath;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE7ECE9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  activityPath.title.isEmpty
                      ? 'Untitled activity path'
                      : activityPath.title,
                  style: const TextStyle(
                    color: Color(0xFF17201D),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _GenericStatusBadge(status: activityPath.status),
            ],
          ),
          if (activityPath.description?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 10),
            Text(
              activityPath.description!,
              style: const TextStyle(color: Color(0xFF17201D), height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}

class _LogPostDetails extends StatelessWidget {
  const _LogPostDetails({required this.details});

  final AdminCommunityPostDetails details;

  @override
  Widget build(BuildContext context) {
    final post = details.post;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _DetailsSection(
          title: 'Post Details',
          children: [
            _DetailRow(label: 'Post ID', value: post.id),
            _DetailRow(label: 'Author', value: post.displayAuthor),
            _DetailRow(label: 'Patient ID', value: post.patientId),
            _DetailRow(label: 'Status', value: post.status),
            _DetailRow(label: 'Likes', value: details.likes.length.toString()),
            _DetailRow(
              label: 'Comments',
              value: details.comments.length.toString(),
            ),
            _DetailRow(
              label: 'Images',
              value: post.imageUrls.length.toString(),
            ),
            _DetailRow(label: 'Created at', value: _formatDate(post.createdAt)),
          ],
        ),
        const SizedBox(height: 12),
        _ContentBlock(title: 'Content', value: post.content),
        if (post.imageUrls.isNotEmpty) ...[
          const SizedBox(height: 12),
          _ImageGrid(imageUrls: post.imageUrls),
        ],
        const SizedBox(height: 18),
        _DetailsSection(
          title: 'Liked by',
          children: details.likes.isEmpty
              ? const [_EmptyDetailsMessage('No likes.')]
              : [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final like in details.likes)
                        _PersonChip(
                          name: like.displayAuthor,
                          imageUrl: like.authorAvatarUrl,
                        ),
                    ],
                  ),
                ],
        ),
        const SizedBox(height: 18),
        _DetailsSection(
          title: 'Comments',
          children: details.comments.isEmpty
              ? const [_EmptyDetailsMessage('No comments.')]
              : [_CommentThreadList(comments: details.comments)],
        ),
      ],
    );
  }
}

class _LogCommentDetails extends StatelessWidget {
  const _LogCommentDetails({
    required this.comment,
    required this.relatedPost,
    required this.fields,
  });

  final AdminCommunityComment comment;
  final AdminCommunityPost? relatedPost;
  final Map<String, String> fields;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _DetailsSection(
          title: 'Comment Details',
          children: [
            for (final entry in fields.entries)
              _DetailRow(label: entry.key, value: entry.value),
          ],
        ),
        const SizedBox(height: 12),
        _CommentCard(comment: comment),
        if (relatedPost != null) ...[
          const SizedBox(height: 18),
          _DetailsSection(
            title: 'Related Post',
            children: [
              _DetailRow(label: 'Post ID', value: relatedPost!.id),
              _DetailRow(label: 'Author', value: relatedPost!.displayAuthor),
              _DetailRow(label: 'Status', value: relatedPost!.status),
              _DetailRow(
                label: 'Created at',
                value: _formatDate(relatedPost!.createdAt),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _ContentBlock(title: 'Post content', value: relatedPost!.content),
          if (relatedPost!.imageUrls.isNotEmpty) ...[
            const SizedBox(height: 12),
            _ImageGrid(imageUrls: relatedPost!.imageUrls),
          ],
        ],
      ],
    );
  }
}

class _LogHeaderCard extends StatelessWidget {
  const _LogHeaderCard({
    required this.log,
    required this.actionLabel,
    required this.formattedDate,
  });

  final AdminActivityLog log;
  final String actionLabel;
  final String formattedDate;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE7ECE9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  actionLabel,
                  style: const TextStyle(
                    color: Color(0xFF17201D),
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                formattedDate,
                style: const TextStyle(color: Color(0xFF66736F), fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            log.action,
            style: const TextStyle(color: Color(0xFF9AA7A2), fontSize: 11),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (log.targetType?.trim().isNotEmpty == true)
                _MetaPill(
                  label: 'Target type',
                  value: log.targetType!.replaceAll('_', ' '),
                ),
              if (log.targetId?.trim().isNotEmpty == true)
                _MetaPill(
                  label: 'Target ID',
                  value: log.targetId!,
                  copyable: true,
                ),
              _MetaPill(label: 'Admin ID', value: log.adminId, copyable: true),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.label,
    required this.value,
    this.copyable = false,
  });

  final String label;
  final String value;
  final bool copyable;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 150),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FBF9),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE7ECE9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF66736F),
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 220),
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF17201D),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (copyable) ...[
                const SizedBox(width: 6),
                InkWell(
                  onTap: () => _copyToClipboard(context, value),
                  borderRadius: BorderRadius.circular(4),
                  child: const Padding(
                    padding: EdgeInsets.all(2),
                    child: Icon(
                      Icons.copy_outlined,
                      size: 14,
                      color: Color(0xFF66736F),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

void _copyToClipboard(BuildContext context, String value) {
  Clipboard.setData(ClipboardData(text: value));
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('Copied to clipboard.'),
      duration: Duration(seconds: 1),
    ),
  );
}

class _GenericFieldsView extends StatelessWidget {
  const _GenericFieldsView({
    required this.title,
    required this.targetType,
    required this.fields,
  });

  final String title;
  final String targetType;
  final Map<String, String> fields;

  static const _longTextLabels = {
    'Description',
    'Content',
    'Body',
    'Reason',
    'Note',
    'Resolution Note',
  };

  static const _nameLabelPriority = ['Title', 'Name', 'Sponsor Name', 'Text'];

  static bool _looksLikeImage(String key, String value) {
    final lowerKey = key.toLowerCase();
    final looksLikeUrl =
        value.startsWith('http://') || value.startsWith('https://');
    return looksLikeUrl &&
        (lowerKey.contains('image') ||
            lowerKey.contains('avatar') ||
            lowerKey.contains('cover'));
  }

  static bool _looksLikeLongText(String key, String value) {
    return _longTextLabels.contains(key) || value.length > 60;
  }

  static bool _looksLikeId(String key) {
    final lowerKey = key.toLowerCase();
    return lowerKey == 'id' || lowerKey.endsWith('id');
  }

  static String? _deriveStatus(Map<String, String> remaining) {
    final isDeleted = remaining.remove('Is Deleted');
    final isArchived = remaining.remove('Is Archived');
    final isActive = remaining.remove('Is Active');

    if (isDeleted == 'Yes') return 'Deleted';
    if (isArchived == 'Yes') return 'Archived';
    if (isActive != null) return isActive == 'Yes' ? 'Active' : 'Inactive';
    if (isDeleted != null || isArchived != null) return 'Active';
    return null;
  }

  IconData get _typeIcon {
    switch (targetType) {
      case 'community_activity':
        return Icons.event_outlined;
      case 'activity_path':
        return Icons.route_outlined;
      case 'sponsorship':
        return Icons.volunteer_activism_outlined;
      case 'sponsorship_product':
        return Icons.card_giftcard_outlined;
      case 'affirmation':
        return Icons.format_quote;
      case 'daily_activity':
        return Icons.self_improvement_outlined;
      case 'user':
        return Icons.person_outline;
      default:
        return Icons.article_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final remaining = Map<String, String>.of(fields);

    String? headerName;
    for (final label in _nameLabelPriority) {
      final value = remaining[label]?.trim();
      if (value != null && value.isNotEmpty) {
        headerName = value;
        remaining.remove(label);
        break;
      }
    }

    final status = _deriveStatus(remaining);

    String? coverImageUrl;
    final longTextEntries = <MapEntry<String, String>>[];
    final compactEntries = <MapEntry<String, String>>[];

    for (final entry in remaining.entries) {
      final value = entry.value.trim();
      if (value.isEmpty || value == '-') {
        compactEntries.add(entry);
      } else if (coverImageUrl == null && _looksLikeImage(entry.key, value)) {
        coverImageUrl = value;
      } else if (_looksLikeLongText(entry.key, value)) {
        longTextEntries.add(entry);
      } else {
        compactEntries.add(entry);
      }
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE7ECE9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: const Color(0xFFBFE8D8),
                child: Icon(
                  _typeIcon,
                  color: const Color(0xFF14211D),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      headerName ?? title,
                      style: const TextStyle(
                        color: Color(0xFF17201D),
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      targetType.replaceAll('_', ' '),
                      style: const TextStyle(
                        color: Color(0xFF66736F),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (status != null) ...[
                const SizedBox(width: 8),
                _GenericStatusBadge(status: status),
              ],
            ],
          ),
          if (coverImageUrl != null) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                coverImageUrl,
                height: 150,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  height: 150,
                  width: double.infinity,
                  color: const Color(0xFFE7ECE9),
                  alignment: Alignment.center,
                  child: const Icon(Icons.broken_image_outlined),
                ),
              ),
            ),
          ],
          for (final entry in longTextEntries) ...[
            const SizedBox(height: 14),
            _ContentBlock(title: entry.key, value: entry.value),
          ],
          if (compactEntries.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final entry in compactEntries)
                  _MetaPill(
                    label: entry.key,
                    value: entry.value.isEmpty ? '-' : entry.value,
                    copyable: _looksLikeId(entry.key),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _GenericStatusBadge extends StatelessWidget {
  const _GenericStatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final isPositive = status == 'Active';
    final isNegative = status == 'Deleted';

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
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _DetailsSection extends StatelessWidget {
  const _DetailsSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE7ECE9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF17201D),
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}

class _ContentBlock extends StatelessWidget {
  const _ContentBlock({required this.title, required this.value});

  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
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
            style: const TextStyle(
              color: Color(0xFF66736F),
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          SelectableText(
            value.isEmpty ? '-' : value,
            style: const TextStyle(color: Color(0xFF17201D), height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _ImageGrid extends StatelessWidget {
  const _ImageGrid({required this.imageUrls});

  final List<String> imageUrls;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: imageUrls.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemBuilder: (context, index) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.network(
            imageUrls[index],
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              color: const Color(0xFFE7ECE9),
              alignment: Alignment.center,
              child: const Icon(Icons.broken_image_outlined),
            ),
          ),
        );
      },
    );
  }
}

class _PersonChip extends StatelessWidget {
  const _PersonChip({required this.name, required this.imageUrl});

  final String name;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final hasImage = imageUrl?.trim().isNotEmpty == true;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FBF9),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFE7ECE9)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 13,
            backgroundColor: const Color(0xFFBFE8D8),
            backgroundImage: hasImage ? NetworkImage(imageUrl!) : null,
            child: hasImage
                ? null
                : Text(
                    name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase(),
                    style: const TextStyle(fontSize: 11),
                  ),
          ),
          const SizedBox(width: 8),
          Text(
            name,
            style: const TextStyle(
              color: Color(0xFF17201D),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CommentThreadList extends StatelessWidget {
  const _CommentThreadList({required this.comments});

  final List<AdminCommunityComment> comments;

  @override
  Widget build(BuildContext context) {
    final commentIds = comments.map((comment) => comment.id).toSet();
    final commentsByParentId = <String?, List<AdminCommunityComment>>{};

    for (final comment in comments) {
      final parentId = commentIds.contains(comment.parentId)
          ? comment.parentId
          : null;
      commentsByParentId.putIfAbsent(parentId, () => []).add(comment);
    }

    return Column(
      children: [
        for (final comment in commentsByParentId[null] ?? const [])
          _CommentThreadTile(
            comment: comment,
            commentsByParentId: commentsByParentId,
          ),
      ],
    );
  }
}

class _CommentThreadTile extends StatelessWidget {
  const _CommentThreadTile({
    required this.comment,
    required this.commentsByParentId,
    this.depth = 0,
  });

  final AdminCommunityComment comment;
  final Map<String?, List<AdminCommunityComment>> commentsByParentId;
  final int depth;

  @override
  Widget build(BuildContext context) {
    final replies = commentsByParentId[comment.id] ?? const [];
    final clampedDepth = depth > 3 ? 3 : depth;

    return Padding(
      padding: EdgeInsets.only(left: clampedDepth * 18),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (depth > 0)
              Container(
                width: 2,
                margin: const EdgeInsets.only(right: 12, bottom: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFD7E4DE),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            Expanded(
              child: Column(
                children: [
                  _CommentCard(comment: comment),
                  for (final reply in replies)
                    _CommentThreadTile(
                      comment: reply,
                      commentsByParentId: commentsByParentId,
                      depth: depth + 1,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CommentCard extends StatelessWidget {
  const _CommentCard({required this.comment});

  final AdminCommunityComment comment;

  @override
  Widget build(BuildContext context) {
    final avatarUrl = comment.authorAvatarUrl;
    final hasImage = avatarUrl?.trim().isNotEmpty == true;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.only(bottom: 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFE7ECE9))),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 17,
            backgroundColor: const Color(0xFFBFE8D8),
            backgroundImage: hasImage ? NetworkImage(avatarUrl!) : null,
            child: hasImage
                ? null
                : Text(
                    comment.displayAuthor.trim().isEmpty
                        ? '?'
                        : comment.displayAuthor.trim()[0].toUpperCase(),
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        comment.displayAuthor,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF17201D),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (comment.isDeleted) ...[
                      const SizedBox(width: 8),
                      const _CommentStatusBadge(label: 'Deleted'),
                    ],
                    if (comment.isArchived) ...[
                      const SizedBox(width: 8),
                      const _CommentStatusBadge(label: 'Archived'),
                    ],
                    Text(
                      _formatDate(comment.createdAt),
                      style: const TextStyle(
                        color: Color(0xFF66736F),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SelectableText(
                  comment.content,
                  style: const TextStyle(
                    color: Color(0xFF46534F),
                    height: 1.35,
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

class _CommentStatusBadge extends StatelessWidget {
  const _CommentStatusBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final isDeleted = label == 'Deleted';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: isDeleted ? const Color(0xFFFFECEC) : const Color(0xFFFFF3CD),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: isDeleted ? const Color(0xFFB3261E) : const Color(0xFF8A5A00),
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _EmptyDetailsMessage extends StatelessWidget {
  const _EmptyDetailsMessage(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Text(
      message,
      style: const TextStyle(
        color: Color(0xFF66736F),
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF66736F),
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: const TextStyle(
                color: Color(0xFF17201D),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LogChip extends StatelessWidget {
  const _LogChip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F3),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFF66736F),
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
