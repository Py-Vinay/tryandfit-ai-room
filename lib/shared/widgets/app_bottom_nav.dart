import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/router/app_routes.dart';

/// Shared bottom nav for the 4 main tab screens (Home, Outfits, Credits,
/// Profile). "Outfits" links to the Outfit Collection screen — a merged
/// grid of the catalog and the user's own captured/uploaded/AI-described
/// outfits. There's no "generate" step reachable directly from this tab;
/// a try-on only starts from a specific outfit's detail screen.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({super.key, required this.currentIndex});

  final int currentIndex;

  static const _routes = [
    AppRoutes.home,
    AppRoutes.myOutfits,
    AppRoutes.credits,
    AppRoutes.profile,
  ];

  @override
  Widget build(BuildContext context) {
    return BottomNavigationBar(
      currentIndex: currentIndex,
      onTap: (index) {
        if (index == currentIndex) return;
        context.go(_routes[index]);
      },
      items: const [
        BottomNavigationBarItem(
          icon: Icon(Icons.home_outlined),
          activeIcon: Icon(Icons.home),
          label: 'Home',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.checkroom_outlined),
          activeIcon: Icon(Icons.checkroom),
          label: 'Outfits',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.bolt_outlined),
          activeIcon: Icon(Icons.bolt),
          label: 'Credits',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.person_outline),
          activeIcon: Icon(Icons.person),
          label: 'Profile',
        ),
      ],
    );
  }
}
