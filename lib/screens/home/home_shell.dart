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

class _HomeShellState extends State<HomeShell>
    with SingleTickerProviderStateMixin {
  int _selectedIndex = 0;

  /// Tab baru memudar masuk. IndexedStack tetap dipakai agar posisi gulir
  /// dan state tiap tab tidak hilang saat berpindah.
  late final AnimationController _tabFade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    value: 1,
  );
  late final Animation<double> _tabOpacity = CurvedAnimation(
    parent: _tabFade,
    curve: HouseMotion.enter,
  );

  @override
  void dispose() {
    _tabFade.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    if (index == _selectedIndex) return;
    HouseHaptics.tap();
    setState(() => _selectedIndex = index);
    if (context.motion.ambient) _tabFade.forward(from: 0);
  }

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
      body: FadeTransition(
        opacity: _tabOpacity,
        child: IndexedStack(
          index: safeIndex,
          children: [
            // Tab tersembunyi tidak menjalankan animasi (hemat baterai).
            for (var i = 0; i < _pages.length; i++)
              TickerMode(enabled: i == safeIndex, child: _pages[i]),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: context.house.hairline)),
        ),
        child: NavigationBar(
          selectedIndex: safeIndex,
          onDestinationSelected: _selectTab,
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
