import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../controllers/community_activity_controller.dart';
import '../../controllers/notification_controller.dart';
import '../../controllers/post_controller.dart';
import '../../controllers/user_profile_controller.dart';
import '../../models/listener.dart';
import '../../models/notification_item.dart';
import '../../repositories/community_activity_table_repository.dart';
import '../../repositories/listener_repository.dart';
import '../../services/subscription_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/gradient_background.dart';
import 'apply_listener.dart';
import 'community_activity_detail.dart';
import 'listener_chat.dart';
import 'post_detail.dart';
import 'public_profile.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  final NotificationController _controller = NotificationController.instance;
  final PostController _postController = PostController();
  final UserProfileController _profileController = UserProfileController();
  final CommunityActivityRepository _activityRepo =
      CommunityActivityRepository();
  final ListenerRepository _listenerRepo = ListenerRepository();
  final SubscriptionService _subscriptionService = SubscriptionService();

  bool _isOpeningNotification = false;

  static const String _subscriptionExpiredChatMessage =
      'Your Mindly Premium subscription has ended. Resubscribe from the Chat tab to keep chatting with your listener.';

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onUpdate);
    _controller.ensureStarted();
  }

  @override
  void dispose() {
    _controller.removeListener(_onUpdate);
    _postController.dispose();
    _profileController.dispose();
    super.dispose();
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  Future<void> _handleTap(NotificationItem notification) async {
    await _controller.markAsRead(notification);
    if (_isOpeningNotification) return;

    _isOpeningNotification = true;
    try {
      await _openNotification(notification);
    } finally {
      _isOpeningNotification = false;
    }
  }

  Future<void> _openNotification(NotificationItem notification) async {
    switch (notification.type) {
      case 'post_liked':
      case 'post_commented':
      case 'comment_replied':
      case 'comment_liked':
        await _openPost(notification.data['post_id']?.toString());
        return;
      case 'new_follower':
        final actorId = notification.data['actor_id']?.toString();
        if (actorId == null || !mounted) return;
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PublicProfilePage(
              patientId: actorId,
              fallbackName: 'Patient',
            ),
          ),
        );
        return;
      case 'activity_registered':
      case 'activity_cancelled':
      case 'activity_reminder':
        await _openActivity(notification.data['activity_id']?.toString());
        return;
      case 'listener_message':
      case 'listener_request_accepted':
      case 'listener_request_rejected':
        await _openListenerConversation(
          notification.data['conversation_id']?.toString(),
        );
        return;
      case 'listener_application_approved':
      case 'listener_application_rejected':
        if (!mounted) return;
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ApplyListenerPage()),
        );
        return;
      default:
        // Informational only (e.g. moderation warnings, daily reminders) —
        // marking as read above is the whole interaction.
        return;
    }
  }

  Future<void> _openPost(String? postId) async {
    if (postId == null) return;
    final post = await _profileController.getPostByIdForActivity(postId);
    if (post == null || !mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            PostDetailPage(post: post, postController: _postController),
      ),
    );
  }

  Future<void> _openActivity(String? activityId) async {
    if (activityId == null) return;
    final activity = await _activityRepo.getActivityById(activityId);
    if (activity == null || !mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CommunityActivityDetailPage(
          activity: activity,
          controller: CommunityActivityController(),
        ),
      ),
    );
  }

  Future<void> _openListenerConversation(String? conversationId) async {
    if (conversationId == null) return;

    final info = await _listenerRepo.getConversationWithParties(
      conversationId,
    );
    if (info == null || !mounted) return;

    final currentUserId = Supabase.instance.client.auth.currentUser?.id;
    final patientId = info['patient_id']?.toString();
    final listenerProfileId = info['listener_id']?.toString();
    if (currentUserId == null || patientId == null || listenerProfileId == null) {
      return;
    }

    final isListenerSide = patientId != currentUserId;

    ListenerModel listener;
    if (isListenerSide) {
      final patientMap = info['patients'] as Map<String, dynamic>?;
      listener = ListenerModel(
        id: listenerProfileId,
        name: patientMap?['name']?.toString() ?? 'Patient',
        profileUrl: patientMap?['avatar_url']?.toString(),
        rating: 5.0,
        totalSessions: 0,
        status: 'available',
      );
    } else {
      final listenerMap = info['listener'] as Map<String, dynamic>?;
      if (listenerMap == null) return;
      listener = ListenerModel.fromMap(listenerMap);
    }

    final hasActiveSubscription = isListenerSide
        ? true
        : await _subscriptionService.hasActiveSubscription();

    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ListenerChatPage(
          listener: listener,
          conversationId: conversationId,
          isListenerSide: isListenerSide,
          readOnly: !isListenerSide && !hasActiveSubscription,
          readOnlyMessage: (!isListenerSide && !hasActiveSubscription)
              ? _subscriptionExpiredChatMessage
              : null,
        ),
      ),
    );
  }

  IconData _iconFor(String type) {
    switch (type) {
      case 'post_liked':
      case 'comment_liked':
        return Icons.favorite_rounded;
      case 'post_commented':
      case 'comment_replied':
        return Icons.chat_bubble_outline_rounded;
      case 'new_follower':
        return Icons.person_add_alt_1_rounded;
      case 'moderation_warning':
        return Icons.warning_amber_rounded;
      case 'listener_message':
        return Icons.headset_mic_outlined;
      case 'listener_request_accepted':
        return Icons.check_circle_outline_rounded;
      case 'listener_request_rejected':
        return Icons.cancel_outlined;
      case 'listener_application_approved':
        return Icons.volunteer_activism_outlined;
      case 'listener_application_rejected':
        return Icons.cancel_outlined;
      case 'activity_registered':
        return Icons.event_available_outlined;
      case 'activity_cancelled':
        return Icons.event_busy_outlined;
      case 'activity_reminder':
        return Icons.notifications_active_outlined;
      case 'daily_checkin_reminder':
        return Icons.self_improvement_outlined;
      default:
        return Icons.notifications_outlined;
    }
  }

  Color _iconColorFor(String type) {
    switch (type) {
      case 'moderation_warning':
      case 'listener_request_rejected':
      case 'listener_application_rejected':
      case 'activity_cancelled':
        return context.colors.danger;
      case 'post_liked':
      case 'comment_liked':
        return context.colors.danger;
      case 'listener_request_accepted':
      case 'listener_application_approved':
      case 'activity_registered':
        return context.colors.success;
      default:
        return context.colors.ink.withValues(alpha: 0.70);
    }
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final notifications = _controller.notifications;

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
            'Notifications',
            style: TextStyle(color: context.colors.ink, fontWeight: FontWeight.bold),
          ),
          actions: [
            if (_controller.unreadCount > 0)
              TextButton(
                onPressed: _controller.markAllAsRead,
 child: Text(
                  'Mark all read',
                  style: TextStyle(color: context.colors.ink.withValues(alpha: 0.70), fontSize: 13),
                ),
              ),
          ],
        ),
        body: SafeArea(
          child: _controller.isLoading && notifications.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : notifications.isEmpty
              ? _emptyState()
              : RefreshIndicator(
                  onRefresh: _controller.load,
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: notifications.length,
                    itemBuilder: (_, index) =>
                        _notificationTile(notifications[index]),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.notifications_none_rounded,
              color: context.colors.ink.withValues(alpha: 0.5),
              size: 56,
            ),
            const SizedBox(height: 16),
 Text(
              'No notifications yet',
              style: TextStyle(
                color: context.colors.ink,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Likes, comments, listener messages and more will show up here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.colors.ink.withValues(alpha: 0.6), height: 1.35),
            ),
          ],
        ),
      ),
    );
  }

  Widget _notificationTile(NotificationItem notification) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppCard.radius),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppCard.radius),
          onTap: () => _handleTap(notification),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: AppCard.decoration(context, emphasized: !notification.isRead),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: context.colors.ink.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppCard.smallRadius),
                  ),
                  child: Icon(
                    _iconFor(notification.type),
                    color: _iconColorFor(notification.type),
                    size: 19,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        notification.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.colors.ink,
                          fontSize: 14.5,
                          fontWeight: notification.isRead
                              ? FontWeight.w600
                              : FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        notification.body,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.colors.ink.withValues(alpha: 0.68),
                          fontSize: 13,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _timeAgo(notification.createdAt),
                        style: TextStyle(
                          color: context.colors.ink.withValues(alpha: 0.42),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!notification.isRead)
                  Container(
                    margin: const EdgeInsets.only(left: 8, top: 4),
                    width: 8,
                    height: 8,
 decoration: BoxDecoration(
                      color: context.colors.success,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
