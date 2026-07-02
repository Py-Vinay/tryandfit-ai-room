import 'package:go_router/go_router.dart';
import 'app_routes.dart';
import '../../features/auth/screens/splash_screen.dart';
import '../../features/auth/screens/onboarding_screen.dart';
import '../../features/home/screens/home_screen.dart';
import '../../features/camera/screens/camera_screen.dart';
import '../../features/outfits/screens/outfit_source_picker_screen.dart';
import '../../features/outfits/screens/ai_describe_outfit_screen.dart';
import '../../features/outfits/screens/outfit_catalog_screen.dart';
import '../../features/processing/screens/processing_screen.dart';
import '../../features/result/screens/result_screen.dart';
import '../../features/credits/screens/credits_screen.dart';
import '../../features/profile/screens/profile_screen.dart';
import '../../features/history/screens/history_screen.dart';

/// Single source of truth for app navigation. Using go_router (rather
/// than raw Navigator.push) gives every screen a real URL-like path,
/// which matters for deep links later (e.g. a push notification that
/// opens straight to the Credits screen) and keeps back-button behavior
/// predictable across the multi-step try-on flow.
final appRouter = GoRouter(
  initialLocation: AppRoutes.splash,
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
      path: AppRoutes.outfitCatalog,
      builder: (context, state) => const OutfitCatalogScreen(),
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
  ],
);
