import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/notification_provider.dart';
import '../../providers/settings_provider.dart';
import '../control/control_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../notifications/notifications_screen.dart';
import '../settings/settings_screen.dart';

/// Kerangka utama dengan bilah navigasi bawah (Bottom Navigation Bar).
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;

  static const List<Widget> _pages = [
    DashboardScreen(),
    ControlScreen(),
    NotificationsScreen(),
    SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final unreadCount = context.select<NotificationProvider, int>(
      (p) => p.unreadCount,
    );
    final alertsEnabled = context.select<SettingsProvider, bool>(
      (s) => s.alertsEnabled,
    );
    final safeIndex = _selectedIndex.clamp(0, _pages.length - 1);

    return Scaffold(
      body: IndexedStack(index: safeIndex, children: _pages),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: AppTheme.cardBorder(context))),
        ),
        child: NavigationBar(
          selectedIndex: safeIndex,
          onDestinationSelected: (index) {
            setState(() => _selectedIndex = index);
          },
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard_rounded),
              label: 'Dashboard',
            ),
            const NavigationDestination(
              icon: Icon(Icons.tune_outlined),
              selectedIcon: Icon(Icons.tune_rounded),
              label: 'Kontrol',
            ),
            NavigationDestination(
              icon: Badge.count(
                count: unreadCount,
                isLabelVisible: alertsEnabled && unreadCount > 0,
                child: Icon(
                  alertsEnabled
                      ? Icons.notifications_outlined
                      : Icons.notifications_off_outlined,
                ),
              ),
              selectedIcon: Badge.count(
                count: unreadCount,
                isLabelVisible: alertsEnabled && unreadCount > 0,
                child: Icon(
                  alertsEnabled
                      ? Icons.notifications_rounded
                      : Icons.notifications_off_rounded,
                ),
              ),
              label: 'Notifikasi',
            ),
            const NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings_rounded),
              label: 'Pengaturan',
            ),
          ],
        ),
      ),
    );
  }
}
