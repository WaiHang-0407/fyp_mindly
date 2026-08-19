import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

import '../controllers/notification_controller.dart';
import '../presentation/screens/notifications.dart';

class NotificationBellButton extends StatefulWidget {
  const NotificationBellButton({super.key});

  @override
  State<NotificationBellButton> createState() =>
      _NotificationBellButtonState();
}

class _NotificationBellButtonState extends State<NotificationBellButton> {
  final NotificationController _controller = NotificationController.instance;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onUpdate);
    _controller.ensureStarted();
  }

  @override
  void dispose() {
    _controller.removeListener(_onUpdate);
    super.dispose();
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final unread = _controller.unreadCount;

    return IconButton(
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
 Icon(Icons.notifications_outlined, color: context.colors.ink),
          if (unread > 0)
            Positioned(
              right: -4,
              top: -4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                constraints: const BoxConstraints(minWidth: 15, minHeight: 15),
                decoration: BoxDecoration(
                  color: context.colors.danger,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0xFF113468), width: 1.5),
                ),
                child: Text(
                  unread > 9 ? '9+' : '$unread',
                  textAlign: TextAlign.center,
 style: TextStyle(
                    color: context.colors.ink,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    height: 1.3,
                  ),
                ),
              ),
            ),
        ],
      ),
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const NotificationsPage()),
      ),
    );
  }
}
