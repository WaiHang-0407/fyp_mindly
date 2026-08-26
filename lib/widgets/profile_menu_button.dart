import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../presentation/screens/activity_history.dart';
import '../presentation/screens/listener_dashboard.dart';
import '../presentation/screens/login.dart';
import '../presentation/screens/profile.dart';
import '../presentation/screens/profile_post_list.dart';
import '../repositories/feedback_repository.dart';
import '../repositories/user_role_repository.dart';
import '../services/auth_service.dart';
import '../theme/theme_mode_controller.dart';
import 'rating_dialog.dart';

/// Avatar button shown in every main tab's app bar (top right, next to the
/// notification bell). Tapping it opens the shared profile bottom sheet
/// (profile, activity history, saved/archived posts, listener mode, logout).
class ProfileMenuButton extends StatefulWidget {
  final bool useListenerBottomNav;

  const ProfileMenuButton({super.key, this.useListenerBottomNav = false});

  @override
  State<ProfileMenuButton> createState() => _ProfileMenuButtonState();
}

class _ProfileMenuButtonState extends State<ProfileMenuButton> {
  final UserRoleRepository _roleRepo = UserRoleRepository();
  final FeedbackRepository _feedbackRepo = FeedbackRepository();

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: _buildAvatar(),
      onPressed: _showProfileMenu,
    );
  }

  Widget _buildAvatar() {
    return FutureBuilder(
      future: Supabase.instance.client
          .from('patients')
          .select('avatar_url, name')
          .eq('id', Supabase.instance.client.auth.currentUser!.id)
          .maybeSingle(),
      builder: (_, snapshot) {
        final data = snapshot.data;
        final avatarUrl = data?['avatar_url'];
        final name = data?['name'] ?? 'A';
        return CircleAvatar(
          radius: 16,
          backgroundColor: context.colors.ink.withValues(alpha: 0.24),
          backgroundImage: avatarUrl != null ? NetworkImage(avatarUrl) : null,
          child: avatarUrl == null
              ? Text(
                  name[0].toUpperCase(),
 style: TextStyle(
                    color: context.colors.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                )
              : null,
        );
      },
    );
  }

  Future<void> _showProfileMenu() async {
    final action = await showModalBottomSheet<VoidCallback>(
      context: context,
      backgroundColor: context.colors.dialogSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => FutureBuilder<String?>(
        future: _roleRepo.getCurrentUserRole(),
        builder: (context, snapshot) {
          final role = snapshot.data;
          final canUseListenerMode =
              role == 'listener' || role == 'patient_listener';

          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 8, bottom: 4),
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.colors.ink.withValues(alpha: 0.24),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),

                if (canUseListenerMode)
                  ListTile(
                    leading: const Icon(
                      Icons.headset_mic_outlined,
                      color: Colors.lightBlueAccent,
                    ),
                    title: const Text(
                      'Switch to Listener Mode',
                      style: TextStyle(color: Colors.lightBlueAccent),
                    ),
                    onTap: () => Navigator.pop(
                      context,
                      () => _openMenuPage(const ListenerDashboardPage()),
                    ),
                  ),

                ListTile(
 leading: Icon(
                    Icons.person_outline,
                    color: context.colors.ink.withValues(alpha: 0.70),
                  ),
 title: Text(
                    'View My Profile',
                    style: TextStyle(color: context.colors.ink.withValues(alpha: 0.70)),
                  ),
                  onTap: () => Navigator.pop(
                    context,
                    () => _openMenuPage(
                      ProfilePage(useListenerBottomNav: widget.useListenerBottomNav),
                    ),
                  ),
                ),

                ListTile(
 leading: Icon(Icons.history, color: context.colors.ink.withValues(alpha: 0.70)),
 title: Text(
                    'Activity History',
                    style: TextStyle(color: context.colors.ink.withValues(alpha: 0.70)),
                  ),
                  onTap: () => Navigator.pop(
                    context,
                    () => _openMenuPage(const ActivityHistoryPage()),
                  ),
                ),

                ListTile(
 leading: Icon(
                    Icons.bookmark_border,
                    color: context.colors.ink.withValues(alpha: 0.70),
                  ),
 title: Text(
                    'Saved Posts',
                    style: TextStyle(color: context.colors.ink.withValues(alpha: 0.70)),
                  ),
                  onTap: () => Navigator.pop(
                    context,
                    () => _openMenuPage(const SavedPostsPage()),
                  ),
                ),

                ListTile(
 leading: Icon(
                    Icons.archive_outlined,
                    color: context.colors.ink.withValues(alpha: 0.70),
                  ),
 title: Text(
                    'Archived Posts',
                    style: TextStyle(color: context.colors.ink.withValues(alpha: 0.70)),
                  ),
                  onTap: () => Navigator.pop(
                    context,
                    () => _openMenuPage(const ArchivedPostsPage()),
                  ),
                ),

                ListTile(
                  leading: Icon(
                    Icons.chat_bubble_outline,
                    color: context.colors.ink.withValues(alpha: 0.70),
                  ),
                  title: Text(
                    'Send Feedback',
                    style: TextStyle(color: context.colors.ink.withValues(alpha: 0.70)),
                  ),
                  onTap: () => Navigator.pop(
                    context,
                    () => _openFeedbackDialog(role),
                  ),
                ),

                ListenableBuilder(
                  listenable: ThemeModeController.instance,
                  builder: (context, _) {
                    final isDark =
                        ThemeModeController.instance.mode == ThemeMode.dark;
                    return SwitchListTile(
                      secondary: Icon(
                        isDark ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
                        color: context.colors.ink.withValues(alpha: 0.70),
                      ),
                      title: Text(
                        'Dark Mode',
                        style: TextStyle(color: context.colors.ink.withValues(alpha: 0.70)),
                      ),
                      value: isDark,
                      onChanged: (value) {
                        ThemeModeController.instance.setMode(
                          value ? ThemeMode.dark : ThemeMode.light,
                        );
                      },
                    );
                  },
                ),

                ListTile(
 leading: Icon(Icons.logout, color: context.colors.danger),
 title: Text(
                    'Logout',
                    style: TextStyle(color: context.colors.danger),
                  ),
                  onTap: () => Navigator.pop(context, _logout),
                ),
              ],
            ),
          );
        },
      ),
    );

    if (!mounted) return;
    action?.call();
  }

  Future<void> _openFeedbackDialog(String? role) async {
    final result = await showRatingDialog(
      context,
      title: 'Send Feedback',
      subtitle: 'How has your experience with Mindly been so far?',
      submitLabel: 'Submit',
    );

    if (result == null) return;

    try {
      await _feedbackRepo.submitFeedback(
        rating: result.rating,
        message: result.remark,
        role: role,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Thanks for your feedback!')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to submit feedback right now.')),
      );
    }
  }

  void _openMenuPage(Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  Future<void> _logout() async {
    await AuthService().signOut();
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
    );
  }
}
