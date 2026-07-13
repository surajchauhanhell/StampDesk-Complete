import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../utils/platform_utils.dart';

class ResponsiveScaffold extends StatelessWidget {
  const ResponsiveScaffold({
    super.key,
    required this.child,
    required this.location,
  });

  final Widget child;
  final String location;

  static const _destinations = [
    _Destination('Home', Icons.home_rounded, '/home'),
    _Destination('Documents', Icons.description_rounded, '/documents'),
    _Destination('Stamps', Icons.grid_view_rounded, '/stamps'),
    _Destination('Profile', Icons.person_rounded, '/settings'),
  ];

  int get _index {
    final index = _destinations.indexWhere((item) => location.startsWith(item.path));
    return index < 0 ? 0 : index;
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 1000 && !PlatformUtils.isIOS;
    final isTablet = width >= 600 || (PlatformUtils.isIOS && PlatformUtils.isIPad(context));
    final selectedIndex = _index;

    if (isDesktop) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('StampDesk'),
        ),
        body: Row(
          children: [
            NavigationDrawer(
              selectedIndex: selectedIndex,
              onDestinationSelected: (index) => context.go(_destinations[index].path),
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(28, 16, 16, 10),
                  child: Text('Navigation', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
                for (final destination in _destinations)
                  NavigationDrawerDestination(
                    icon: Icon(destination.icon),
                    label: Text(destination.label),
                  ),
              ],
            ),
            Expanded(child: child),
          ],
        ),
      );
    }

    if (isTablet) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: selectedIndex,
              onDestinationSelected: (index) => context.go(_destinations[index].path),
              labelType: NavigationRailLabelType.all,
              leading: const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Icon(Icons.approval_rounded, size: 32),
              ),
              destinations: [
                for (final destination in _destinations)
                  NavigationRailDestination(
                    icon: Icon(destination.icon),
                    label: Text(destination.label),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: child),
          ],
        ),
      );
    }

    if (PlatformUtils.isIOS) {
      return CupertinoPageScaffold(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Expanded(child: child),
              CupertinoTabBar(
                currentIndex: selectedIndex,
                onTap: (index) => context.go(_destinations[index].path),
                items: [
                  for (final destination in _destinations)
                    BottomNavigationBarItem(
                      icon: Icon(destination.icon),
                      label: destination.label,
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) => context.go(_destinations[index].path),
        destinations: [
          for (final destination in _destinations)
            NavigationDestination(
              icon: Icon(destination.icon),
              label: destination.label,
            ),
        ],
      ),
    );
  }
}

class _Destination {
  const _Destination(this.label, this.icon, this.path);

  final String label;
  final IconData icon;
  final String path;
}
