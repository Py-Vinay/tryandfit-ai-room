import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/constants/app_constants.dart';
import 'firebase_options.dart';
import 'shared/providers/auth_provider.dart';
import 'shared/services/firestore_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const ProviderScope(child: TryAndFitApp()));
}

class TryAndFitApp extends ConsumerWidget {
  const TryAndFitApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Create or update the Firestore user doc whenever auth state changes.
    ref.listen<AsyncValue<User?>>(authStateProvider, (_, next) {
      next.whenData((user) {
        if (user != null) {
          ref.read(firestoreServiceProvider).createOrUpdateUser(user);
        }
      });
    });

    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.dark,
      routerConfig: appRouter,
    );
  }
}
