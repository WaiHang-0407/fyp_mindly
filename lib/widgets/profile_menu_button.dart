import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../presentation/screens/activity_history.dart';
import '../presentation/screens/listener_dashboard.dart';
import '../presentation/screens/login.dart';
import '../presentation/screens/profile.dart';
import '../presentation/screens/profile_post_list.dart';
import '../repositories/user_role_repository.dart';
import '../services/auth_service.dart';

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
          backgroundColor: Colors.white24,
          backgroundImage: avatarUrl != null ? NetworkImage(avatarUrl) : null,
          child: avatarUrl == null
              ? Text(
                  name[0].toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                )
              : null,
        );
      },
    );
  }

  void _showProfileMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A2340),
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
                    color: Colors.white24,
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
                    onTap: () => _openMenuPage(const ListenerDashboardPage()),
                  ),

                ListTile(
                  leading: const Icon(
                    Icons.person_outline,
                    color: Colors.white70,
                  ),
                  title: const Text(
                    'View My Profile',
                    style: TextStyle(color: Colors.white70),
                  ),
                  onTap: () => _openMenuPage(
                    ProfilePage(useListenerBottomNav: widget.useListenerBottomNav),
                  ),
                ),

                ListTile(
                  leading: const Icon(Icons.history, color: Colors.white70),
                  title: const Text(
                    'Activity History',
                    style: TextStyle(color: Colors.white70),
                  ),
                  onTap: () => _openMenuPage(const ActivityHistoryPage()),
                ),

                ListTile(
                  leading: const Icon(
                    Icons.bookmark_border,
                    color: Colors.white70,
                  ),
                  title: const Text(
                    'Saved Posts',
                    style: TextStyle(color: Colors.white70),
                  ),
                  onTap: () => _openMenuPage(const SavedPostsPage()),
                ),

                ListTile(
                  leading: const Icon(
                    Icons.archive_outlined,
                    color: Colors.white70,
                  ),
                  title: const Text(
                    'Archived Posts',
                    style: TextStyle(color: Colors.white70),
                  ),
                  onTap: () => _openMenuPage(const ArchivedPostsPage()),
                ),

                ListTile(
                  leading: const Icon(Icons.logout, color: Colors.redAccent),
                  title: const Text(
                    'Logout',
                    style: TextStyle(color: Colors.redAccent),
                  ),
                  onTap: _logout,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _openMenuPage(Widget page) {
    Navigator.pop(context);
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  Future<void> _logout() async {
    Navigator.pop(context);
    await AuthService().signOut();
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
    );
  }
}
