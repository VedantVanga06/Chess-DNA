import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../theme/chess_dna_theme.dart';

/// Five-destination bottom navigation shell tailored for one-handed Android use.
class MainScaffold extends StatelessWidget {
  const MainScaffold({super.key, required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: dna.surface,
          border: Border(top: BorderSide(color: dna.border)),
        ),
        child: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: (idx) => navigationShell.goBranch(
            idx,
            initialLocation: idx == navigationShell.currentIndex,
          ),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.wb_sunny_outlined),
              selectedIcon: Icon(Icons.wb_sunny_rounded),
              label: 'Today',
            ),
            NavigationDestination(
              icon: Icon(Icons.insights_outlined),
              selectedIcon: Icon(Icons.insights_rounded),
              label: 'Analyze',
            ),
            NavigationDestination(
              icon: Icon(Icons.extension_outlined),
              selectedIcon: Icon(Icons.extension_rounded),
              label: 'Practice',
            ),
            NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book_rounded),
              label: 'Learn',
            ),
            NavigationDestination(
              icon: Icon(Icons.explore_outlined),
              selectedIcon: Icon(Icons.explore_rounded),
              label: 'Coach',
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact reusable top-level action icons for Profile, Progress, and Settings.
class TopBarActions extends StatelessWidget {
  const TopBarActions({super.key});

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Progress & activity',
          icon: Icon(
            Icons.calendar_today_outlined,
            size: 20,
            color: dna.inkSecondary,
          ),
          onPressed: () => context.push('/progress'),
        ),
        IconButton(
          tooltip: 'Settings & profile',
          icon: Icon(Icons.tune_rounded, size: 22, color: dna.inkSecondary),
          onPressed: () => context.push('/settings'),
        ),
      ],
    );
  }
}
