import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/layout/responsive.dart';

class NavItem {
  const NavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    this.badge = 0,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;

  /// Angka lencana (mis. jumlah pendaftar menunggu); 0 = tanpa lencana.
  final int badge;
}

/// Navigasi adaptif: bar bawah di layar sempit, NavigationRail di layar lebar
/// (diperluas dengan label pada ≥ 1000 dp).
class AdaptiveShell extends StatelessWidget {
  const AdaptiveShell({
    super.key,
    required this.navigationShell,
    required this.items,
  });

  final StatefulNavigationShell navigationShell;
  final List<NavItem> items;

  void _select(int i) => navigationShell.goBranch(
        i,
        // Ketuk tab aktif lagi = kembali ke awal tab.
        initialLocation: i == navigationShell.currentIndex,
      );

  Widget _icon(NavItem item, bool selected) {
    final icon = Icon(selected ? item.selectedIcon : item.icon);
    if (item.badge <= 0) return icon;
    return Badge.count(count: item.badge, child: icon);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final index = navigationShell.currentIndex;

    if (width < Breakpoints.compact) {
      return Scaffold(
        body: navigationShell,
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: _select,
          destinations: [
            for (final item in items)
              NavigationDestination(
                icon: _icon(item, false),
                selectedIcon: _icon(item, true),
                label: item.label,
              ),
          ],
        ),
      );
    }

    final extended = width >= Breakpoints.expanded;
    return Scaffold(
      body: Row(
        children: [
          SafeArea(
            child: NavigationRail(
              selectedIndex: index,
              onDestinationSelected: _select,
              extended: extended,
              labelType: extended
                  ? NavigationRailLabelType.none
                  : NavigationRailLabelType.all,
              destinations: [
                for (final item in items)
                  NavigationRailDestination(
                    icon: _icon(item, false),
                    selectedIcon: _icon(item, true),
                    label: Text(item.label),
                  ),
              ],
            ),
          ),
          VerticalDivider(
              width: 1, color: Theme.of(context).colorScheme.outline),
          Expanded(child: navigationShell),
        ],
      ),
    );
  }
}
