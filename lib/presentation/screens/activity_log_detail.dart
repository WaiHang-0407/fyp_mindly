import 'package:flutter/material.dart';
import '../../controllers/post_controller.dart';
import '../../models/post.dart';
import '../../models/user_activity_log.dart';
import '../../theme/app_theme.dart';
import '../../widgets/gradient_background.dart';
import 'post_detail.dart';

class ActivityLogDetailPage extends StatelessWidget {
  final UserActivityLog log;
  final Post? post;
  final String statusTitle;
  final String statusMessage;
  final bool canOpenPost;
  final PostController postController;

  const ActivityLogDetailPage({
    super.key,
    required this.log,
    required this.post,
    required this.statusTitle,
    required this.statusMessage,
    required this.canOpenPost,
    required this.postController,
  });

  @override
  Widget build(BuildContext context) {
    return GradientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Image.asset('assets/images/back.png', height: 24, width: 24),
            onPressed: () => Navigator.pop(context),
          ),
 title: Text(
            'Activity',
            style: TextStyle(color: context.colors.ink, fontWeight: FontWeight.bold),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              log.displayAction,
 style: TextStyle(
                color: context.colors.ink,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _formatDate(log.createdAt),
 style: TextStyle(color: context.colors.ink.withValues(alpha: 0.54), fontSize: 13),
            ),
            const SizedBox(height: 18),
            _statusPanel(context),
            if (post != null) ...[
              const SizedBox(height: 18),
              _postPreview(context),
            ],
            const SizedBox(height: 24),
            if (canOpenPost && post != null)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PostDetailPage(
                        post: post!,
                        postController: postController,
                      ),
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.colors.ink,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    'View Post',
                    style: TextStyle(
                      color: context.colors.inkInverse,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _statusPanel(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppCard.decoration(context, radius: AppCard.smallRadius),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
 Icon(Icons.info_outline, color: context.colors.ink.withValues(alpha: 0.70), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  statusTitle,
 style: TextStyle(
                    color: context.colors.ink,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  statusMessage,
 style: TextStyle(color: context.colors.ink.withValues(alpha: 0.60), fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _postPreview(BuildContext context) {
    final p = post!;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppCard.decoration(context, radius: AppCard.smallRadius),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: context.colors.ink.withValues(alpha: 0.24),
                child: Text(
                  (p.authorName ?? 'A')[0].toUpperCase(),
 style: TextStyle(color: context.colors.ink, fontSize: 12),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  p.authorName ?? 'Anonymous',
 style: TextStyle(
                    color: context.colors.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (p.isDeleted || p.isArchived)
                Text(
                  p.isDeleted ? 'Deleted' : 'Archived',
 style: TextStyle(color: context.colors.ink.withValues(alpha: 0.38), fontSize: 12),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            p.content,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
 style: TextStyle(color: context.colors.ink.withValues(alpha: 0.70), fontSize: 14),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime dt) =>
      '${dt.day}/${dt.month}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
}
