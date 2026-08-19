import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

import '../presentation/screens/community.dart';
import '../presentation/screens/listener_dashboard.dart';
import '../presentation/screens/profile.dart';

class ListenerBottomNavBar extends StatefulWidget {
  final int currentIndex;

  const ListenerBottomNavBar({super.key, required this.currentIndex});

  @override
  State<ListenerBottomNavBar> createState() => _ListenerBottomNavBarState();
}

class _ListenerBottomNavBarState extends State<ListenerBottomNavBar> {
  static const _animationDuration = Duration(milliseconds: 260);
  late int _selectedIndex;
  bool _isNavigating = false;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.currentIndex;
  }

  @override
  void didUpdateWidget(covariant ListenerBottomNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      _selectedIndex = widget.currentIndex;
    }
  }

  Future<void> _onTap(BuildContext context, int index) async {
    if (index == _selectedIndex || _isNavigating) return;

    setState(() {
      _selectedIndex = index;
      _isNavigating = true;
    });

    await Future.delayed(_animationDuration);
    if (!context.mounted) return;

    final page = switch (index) {
      0 => const ListenerDashboardPage(),
      1 => const CommunityPage(useListenerBottomNav: true),
      2 => const ProfilePage(useListenerBottomNav: true),
      _ => const ListenerDashboardPage(),
    };

    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => page,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const itemCount = 3;
    const indicatorWidth = 34.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = constraints.maxWidth / itemCount;
        final indicatorLeft =
            (itemWidth * _selectedIndex) + ((itemWidth - indicatorWidth) / 2);

        return Container(
          color: context.colors.dialogSurface,
          child: Stack(
            children: [
              AnimatedPositioned(
                duration: _animationDuration,
                curve: Curves.easeOutCubic,
                left: indicatorLeft,
                top: 0,
                child: Container(
                  width: indicatorWidth,
                  height: 3,
                  decoration: BoxDecoration(
                    color: context.colors.ink,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              BottomNavigationBar(
                currentIndex: _selectedIndex,
                onTap: (index) => _onTap(context, index),
                type: BottomNavigationBarType.fixed,
                selectedItemColor: context.colors.ink,
                unselectedItemColor: context.colors.ink.withValues(alpha: 0.54),
                backgroundColor: Colors.transparent,
                elevation: 0,
                showSelectedLabels: true,
                showUnselectedLabels: true,
                selectedFontSize: 11,
                unselectedFontSize: 11,
                items: const [
                  BottomNavigationBarItem(
                    icon: Icon(Icons.dashboard_outlined),
                    activeIcon: Icon(Icons.dashboard),
                    label: 'Dashboard',
                  ),
                  BottomNavigationBarItem(
                    icon: Icon(Icons.people_outline),
                    activeIcon: Icon(Icons.people),
                    label: 'Community',
                  ),
                  BottomNavigationBarItem(
                    icon: Icon(Icons.person_outline),
                    activeIcon: Icon(Icons.person),
                    label: 'Profile',
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
