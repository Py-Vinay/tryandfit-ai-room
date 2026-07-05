import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'app_routes.dart';
import '../../features/auth/screens/splash_screen.dart';
import '../../features/auth/screens/onboarding_screen.dart';
import '../../features/home/screens/home_screen.dart';
import '../../features/camera/screens/camera_screen.dart';
import '../../features/outfits/screens/outfit_source_picker_screen.dart';
import '../../features/outfits/screens/ai_describe_outfit_screen.dart';
import '../../features/outfits/screens/my_outfits_screen.dart';
import '../../features/outfits/screens/outfit_detail_screen.dart';
import '../../features/processing/screens/processing_screen.dart';
import '../../features/result/screens/result_screen.dart';
import '../../features/credits/screens/credits_screen.dart';
import '../../features/credits/screens/purchase_history_screen.dart';
import '../../features/profile/screens/profile_screen.dart';
import '../../features/profile/screens/saved_looks_screen.dart';
import '../../features/history/screens/history_screen.dart';
import '../../features/developer/screens/developer_screen.dart';
import '../../features/developer/screens/catalog_editor_screen.dart';
import '../../core/constants/app_constants.dart';
import '../../shared/models/outfit.dart';

/// Single source of truth for app navigation. Using go_router (rather
/// than raw Navigator.push) gives every screen a real URL-like path,
/// which matters for deep links later (e.g. a push notification that
/// opens straight to the Credits screen) and keeps back-button behavior
/// predictable across the multi-step try-on flow.

/// Routes reachable without being signed in. Everything else redirects to
/// onboarding if there's no authenticated user — stops e.g. typing
/// `/processing` directly in the URL bar on web from reaching
/// upload/AI-generation screens while signed out (StorageService would
/// otherwise fall back to a `'guest'` uid that storage.rules now rejects).
const _publicRoutes = {AppRoutes.splash, AppRoutes.onboarding};

final appRouter = GoRouter(
  initialLocation: AppRoutes.splash,
  refreshListenable:
      GoRouterRefreshStream(FirebaseAuth.instance.authStateChanges()),
  redirect: (context, state) {
    final user = FirebaseAuth.instance.currentUser;
    final isSignedIn = user != null;
    final isPublicRoute = _publicRoutes.contains(state.matchedLocation);
    if (!isSignedIn && !isPublicRoute) return AppRoutes.onboarding;

    final isDeveloperRoute = state.matchedLocation.startsWith(AppRoutes.developer);
    if (isDeveloperRoute && user?.email != AppConfig.developerEmail) {
      return AppRoutes.home;
    }
    return null;
  },
  routes: [
    GoRoute(
      path: AppRoutes.splash,
      builder: (context, state) => const SplashScreen(),
    ),
    GoRoute(
      path: AppRoutes.onboarding,
      builder: (context, state) => const OnboardingScreen(),
    ),
    GoRoute(
      path: AppRoutes.home,
      builder: (context, state) => const HomeScreen(),
    ),
    GoRoute(
      path: AppRoutes.camera,
      builder: (context, state) => const CameraScreen(),
    ),
    GoRoute(
      path: AppRoutes.outfitSourcePicker,
      builder: (context, state) => const OutfitSourcePickerScreen(),
    ),
    GoRoute(
      path: AppRoutes.aiDescribeOutfit,
      builder: (context, state) => const AiDescribeOutfitScreen(),
    ),
    GoRoute(
      path: AppRoutes.myOutfits,
      builder: (context, state) => const MyOutfitsScreen(),
    ),
    GoRoute(
      path: AppRoutes.outfitDetail,
      builder: (context, state) =>
          OutfitDetailScreen(args: state.extra as OutfitDetailArgs),
    ),
    GoRoute(
      path: AppRoutes.processing,
      builder: (context, state) => const ProcessingScreen(),
    ),
    GoRoute(
      path: AppRoutes.result,
      builder: (context, state) => const ResultScreen(),
    ),
    GoRoute(
      path: AppRoutes.credits,
      builder: (context, state) => const CreditsScreen(),
    ),
    GoRoute(
      path: AppRoutes.profile,
      builder: (context, state) => const ProfileScreen(),
    ),
    GoRoute(
      path: AppRoutes.history,
      builder: (context, state) => const HistoryScreen(),
    ),
    GoRoute(
      path: AppRoutes.purchaseHistory,
      builder: (context, state) => const PurchaseHistoryScreen(),
    ),
    GoRoute(
      path: AppRoutes.savedLooks,
      builder: (context, state) => const SavedLooksScreen(),
    ),
    GoRoute(
      path: AppRoutes.developer,
      builder: (context, state) => const DeveloperScreen(),
    ),
    GoRoute(
      path: AppRoutes.catalogEditor,
      builder: (context, state) =>
          CatalogEditorScreen(existing: state.extra as Outfit?),
    ),
  ],
);

/// Converts a [Stream] into a [Listenable] so go_router's
/// `refreshListenable` can re-run `redirect` whenever Firebase auth state
/// changes, not just on the next navigation.
class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<dynamic> stream) {
    notifyListeners();
    _subscription = stream.asBroadcastStream().listen((_) => notifyListeners());
  }

  late final StreamSubscription<dynamic> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
