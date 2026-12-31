import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/auth_session.dart';
import '../../providers/auth_provider.dart';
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

  @override
  Widget build(BuildContext context) {
    final unreadCount = context.select<NotificationProvider, int>(
      (p) => p.unreadCount,
    );
    final alertsEnabled = context.select<SettingsProvider, bool>(
      (s) => s.alertsEnabled,
    );
    final user = context.select<AuthProvider, UserAccount?>((a) => a.user);
    final c = context.house;
    final pages = [
      DashboardScreen(
        userName: user?.name,
        userInitials: user?.initials,
        unreadCount: alertsEnabled ? unreadCount : 0,
        onOpenNotifications: () => _selectTab(2),
      ),
      const ControlScreen(),
      const NotificationsScreen(),
      const SettingsScreen(),
    ];
    final safeIndex = _selectedIndex.clamp(0, pages.length - 1);

    return Scaffold(
      body: FadeTransition(
        opacity: _tabOpacity,
        child: IndexedStack(
          index: safeIndex,
          children: [
            // Tab tersembunyi tidak menjalankan animasi (hemat baterai).
            for (var i = 0; i < pages.length; i++)
              TickerMode(enabled: i == safeIndex, child: pages[i]),
          ],
        ),
      ),
      // Pil mengambang; labelnya tetap ada sebagai tooltip dan untuk TalkBack.
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 12),
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          decoration: ShapeDecoration(
            color: c.surface,
            shape: StadiumBorder(side: BorderSide(color: c.hairline)),
            shadows: const [
              BoxShadow(
                color: Color(0x2414301A),
                blurRadius: 16,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: NavigationBar(
            selectedIndex: safeIndex,
            onDestinationSelected: _selectTab,
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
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
      ),
    );
  }
}
